#!/usr/bin/env bash
# Called through session-stack so the lock, lid monitor and IPC path match.
set -euo pipefail

scripts=$(dirname -- "${BASH_SOURCE[0]}")
launcher="$scripts/open-session-lock.sh"
runtime=${XDG_RUNTIME_DIR:-/run/user/$EUID}
instance=${HYPRLAND_INSTANCE_SIGNATURE:-}
if (( EUID == 0 )) || [[ -z ${WAYLAND_DISPLAY:-} || ! $instance =~ ^[[:alnum:]_.-]{1,180}$ ||
        ! -d $runtime || ! -O $runtime || -z ${SESSION_STACK_LOCK_CONFIG_DIR:-} ]]; then
    echo "Run session-stack from the active Hyprland session as the desktop user." >&2
    exit 1
fi
prefix="$runtime/session-stack-$instance"
marker="$prefix-resume.success"

lock_call() {
    # Never pass the coordinator's flock to a persistent lock client.
    local limit=$1
    shift
    timeout --foreground --kill-after=1 "$limit" "$launcher" "$@" 9>&-
}

resume_authentication() {
    lock_call 9 --resume || {
        echo "Could not resume authentication. Run the matching resume command." >&2
        return 1
    }
}

query() {
    timeout --kill-after=0.25 1 "$@" 2>/dev/null
}

sleep_in_progress() {
    local state
    command -v busctl >/dev/null 2>&1 || return 1
    state=$(query busctl get-property org.freedesktop.login1 \
        /org/freedesktop/login1 org.freedesktop.login1.Manager PreparingForSleep) || return 1
    [[ $state == "b true" ]]
}

restore_after_failed_request() {
    if sleep_in_progress; then
        echo "A sleep operation is already in progress; waiting for wake recovery." >&2
        return 0
    fi
    resume_authentication || true
}

request_sleep() {
    local action=$1
    exec 9>"$prefix-sleep.lock"
    if ! flock --nonblock 9; then
        echo "A sleep request is already active." >&2
        return 1
    fi

    rm -f -- "$marker"
    trap restore_after_failed_request EXIT
    if ! lock_call 13 --prepare-sleep --defer-resume || ! lock_call 5 --confirm-sleep; then
        echo "Could not verify the lock. Cancelling $action." >&2
        return 1
    fi
    systemctl "$action" || return 1
    # systemctl may return before sleep starts. Only logind can signal wake.
    trap - EXIT
}

already_resumed() {
    local modified age status auth
    [[ -f $marker && ! -L $marker ]] || return 1
    modified=$(stat -c %Y "$marker") || return 1
    age=$((EPOCHSECONDS - modified))
    (( age >= 0 && age <= 10 )) || return 1
    local -a ipc=(quickshell ipc --path "$SESSION_STACK_LOCK_CONFIG_DIR" call lockPrototype)
    status=$(query "${ipc[@]}" status) && [[ $status == secure ]] || return 1
    auth=$(query "${ipc[@]}" authStatus) || return 1
    jq -se 'length == 1 and .[0].sleepPending == false' <<<"$auth" >/dev/null 2>&1
}

set_dpms() {
    local deadline=$((${BASH_MONOSECONDS:-$SECONDS} + 5))
    until query hyprctl dispatch "hl.dsp.dpms({ action = \"$1\" })" >/dev/null; do
        (( ${BASH_MONOSECONDS:-$SECONDS} < deadline )) || return 1
        sleep 0.1
    done
}

should_wake_display() {
    local lid deadline=$((${BASH_MONOSECONDS:-$SECONDS} + 5))
    while :; do
        if lid=$(timeout --kill-after=0.25 2 "$SESSION_STACK_LID_MONITOR" --once 2>/dev/null); then
            case "$lid" in
                open) return 0 ;;
                closed)
                    query hyprctl -j monitors all |
                        jq -e 'any(.[]; (.name | startswith("eDP-") | not) and .disabled == false)' >/dev/null
                    return $?
                    ;;
            esac
        fi
        (( ${BASH_MONOSECONDS:-$SECONDS} < deadline )) || return 1
        sleep 0.25
    done
}

display_guard_active() {
    [[ -f $prefix-display.lock ]] || return 1
    flock -n -E 42 "$prefix-display.lock" true && return 1
    [[ $? == 42 ]]
}

resume_session() {
    local manage_display=0
    exec 9>"$prefix-sleep.lock"
    flock --wait 40 9
    if already_resumed; then
        return 0
    fi
    rm -f -- "$marker" || echo "Cannot clear the previous resume marker." >&2
    trap restore_after_failed_request EXIT

    # Only blank a laptop if a matching guard is available to wake it later.
    if display_guard_active; then
        manage_display=1
        set_dpms disable || echo "Could not blank the displays. Checking the lock anyway." >&2
    fi
    lock_call 15 --prepare-sleep --defer-resume || return 1
    if (( manage_display )) && should_wake_display; then
        lock_call 5 --confirm-sleep || return 1
        set_dpms enable
    fi
    trap - EXIT
    resume_authentication
    : >"$marker"
}

case "${1:-}" in
    suspend|hibernate) request_sleep "$1" ;;
    resume-session) resume_session ;;
    sleep-guard) exec "$scripts/session-stack-sleep-guard.py" "$marker" ;;
    display-guard) exec "$scripts/session-stack-display-guard.sh" "$prefix" ;;
    *) exit 2 ;;
esac
