#!/usr/bin/env bash
# Hyprland 0.56.2 leaves eDP disabled after lid open. Only a config reload
# restores it. Keep watching even when a compositor query fails.
set -uo pipefail

lid_monitor="${SESSION_STACK_LID_MONITOR:?Run session-stack display-guard}"
# The resume helper only manages DPMS while this session has a lid watcher.
exec 8>"${1:?Missing session path}-display.lock"
flock -n 8 || exit 1
internal_output_prefix="eDP-"
hyprctl_query_timeout=2
# Hyprland 0.56.2 can stop answering IPC for about 17s during a reload.
hyprctl_reload_timeout=15
hyprctl_kill_after=0.5
reload_attempts=5
reload_settle_interval=0.6
query_retry_budget_seconds=5
# Limit the wait for IPC to recover.
restore_budget_seconds=60
query_retry_interval=0.5

log() {
    printf 'session-stack-display-guard: %s\n' "$*"
}

# DPMS can blank a connected panel. Only a disabled output needs a reload.
internal_output_state() {
    timeout --kill-after="$hyprctl_kill_after" "$hyprctl_query_timeout" \
        hyprctl -j monitors all 2>/dev/null |
        jq -ser --arg prefix "$internal_output_prefix" '
            select(length == 1) | .[0] |
            def internal: .name | startswith($prefix);
            if type != "array" or any(.[]; (.name | type) != "string" or (.disabled | type) != "boolean")
            then error("invalid monitor list")
            elif any(.[]; internal and .disabled) or all(.[]; .disabled) then "reload"
            elif any(.[]; internal and .dpmsStatus == false) then "wake"
            else "ready"
            end
        ' 2>/dev/null
}

reload_compositor() {
    timeout --kill-after="$hyprctl_kill_after" "$hyprctl_reload_timeout" \
        hyprctl reload >/dev/null 2>&1
}

set_dpms_on() {
    timeout --kill-after="$hyprctl_kill_after" "$hyprctl_query_timeout" \
        hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })' >/dev/null 2>&1
}

restore_internal_output() {
    local state rc reloads=0
    local deadline=$((SECONDS + query_retry_budget_seconds))

    while :; do
        state=$(internal_output_state) || state=unknown
        case "$state" in
            ready|wake)
                if (( reloads )); then
                    log "internal output restored after $reloads reload attempt(s)"
                elif [[ $state == ready ]]; then
                    return 0
                fi
                set_dpms_on || log "could not wake the internal panel"
                return 0
                ;;
            unknown)
                if (( reloads == 0 && SECONDS >= deadline )); then
                    log "monitor state unreadable on lid open; attempting a restore anyway"
                elif (( SECONDS < deadline )); then
                    # A reload can stall IPC. Wait for a reply before sending another.
                    sleep "$query_retry_interval"
                    continue
                fi
                ;;
        esac

        if (( reloads == 0 )); then
            deadline=$((SECONDS + restore_budget_seconds))
        elif (( SECONDS >= deadline )); then
            log "could not restore the internal output within ${restore_budget_seconds}s" >&2
            return 1
        elif (( reloads >= reload_attempts )); then
            log "could not restore the internal output after $reloads reload attempts" >&2
            return 1
        fi

        (( ++reloads ))
        reload_compositor
        rc=$?
        if (( rc == 124 || rc == 137 )); then
            log "reload $reloads timed out; checking the panel before retrying"
        elif (( rc != 0 )); then
            log "reload $reloads failed with status $rc"
        fi
        sleep "$reload_settle_interval"
    done
}

if [[ ! -x $lid_monitor ]]; then
    echo "Session Stack lid monitor is missing or not executable: $lid_monitor" >&2
    exit 1
fi

for tool in hyprctl jq timeout; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "Required tool is unavailable: $tool" >&2
        exit 1
    fi
done

# The monitor prints the current state before streaming changes, so starting
# this guard also repairs a session that is already stranded.
while IFS= read -r lid_state; do
    log "observed lid state: $lid_state"
    [[ $lid_state == open ]] && restore_internal_output
done < <("$lid_monitor" 8>&-)

log "lid monitor stream ended; exiting so the unit can restart it"
exit 1
