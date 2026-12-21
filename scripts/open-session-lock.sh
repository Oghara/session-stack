#!/usr/bin/env bash
set -euo pipefail

if (( EUID == 0 )); then
    echo "Run the Session Stack lock as the desktop user, not root." >&2
    exit 1
fi

script_path=$(readlink -f -- "${BASH_SOURCE[0]}")
script_dir=$(cd -- "$(dirname -- "$script_path")" && pwd)
project_root=$(cd -- "$script_dir/.." && pwd)
config_home=${XDG_CONFIG_HOME:-"$HOME/.config"}
config_dir=${SESSION_STACK_LOCK_CONFIG_DIR:-"${config_home}/quickshell/session-stack-lock"}
runtime_dir=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
lid_monitor=${SESSION_STACK_LID_MONITOR:-"${HOME}/.local/bin/session-stack-lid-monitor"}
export SESSION_STACK_SLEEP_MONITOR="$project_root/scripts/session-stack-sleep-monitor.py"
# Runtime directories are shared across all of this user's compositors.
instance=${HYPRLAND_INSTANCE_SIGNATURE:-}
[[ $instance =~ ^[[:alnum:]_.-]{1,180}$ ]] || instance=
session_prefix="$runtime_dir/session-stack-${instance:-unknown}"
hyprlock_owner_marker="$session_prefix-hyprlock.owner"
hyprlock_config=${SESSION_STACK_HYPRLOCK_CONFIG:-"${project_root}/fallback/hyprlock.conf"}
lock_policy_file="${project_root}/system/session-stack-lock-policy"
quickshell_lock_capability='quickshell-session-lock-output-teardown>=1'
# Leave room for three capped queries and a failed-preparation reset under 12s.
prepare_sleep_budget_seconds=6
compositor_query_timeout=1
compositor_query_kill_after=0.25
# Leave time for Hyprlock to secure the session within the sleep budget.
launcher_wait_seconds=4

# --- Backend selection and PAM/Hyprlock preflight checks ---

require_command() {
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "Required command is missing: $1" >&2
        return 1
    fi
}

read_primary_lock_policy() {
    local policy

    [[ -r $lock_policy_file ]] || return 1
    policy=$(sed -n 's/^primary_lock_policy=//p' "$lock_policy_file")
    case "$policy" in
        recovery-only|patched-primary-allowed)
            printf '%s\n' "$policy"
            ;;
        *)
            return 1
            ;;
    esac
}

quickshell_output_lifecycle_capable() {
    command -v pacman >/dev/null 2>&1 \
        && pacman -T "$quickshell_lock_capability" >/dev/null 2>&1
}

quickshell_qt_compatible() {
    if ! timeout --kill-after=0.25 1 quickshell --private-check-compat >&2; then
        echo "QuickShell Qt compatibility check failed; selecting managed Hyprlock." >&2
        return 1
    fi
}

select_lock_backend() {
    local policy

    policy=$(read_primary_lock_policy) || policy=recovery-only
    if [[ $policy == patched-primary-allowed ]] \
            && quickshell_output_lifecycle_capable \
            && quickshell_qt_compatible; then
        printf '%s\n' quickshell
    else
        printf '%s\n' managed-hyprlock
    fi
}

check_pam_service() {
    local service_name=$1
    local source_file="${project_root}/system/pam.d/${service_name}"
    local target_file="/etc/pam.d/${service_name}"

    if [[ ! -f $target_file ]] || ! cmp --silent "$source_file" "$target_file"; then
        echo "Dedicated PAM service is missing or stale: $target_file" >&2
        return 1
    fi

    if [[ $(stat -c '%U:%G:%a' "$target_file") != "root:root:644" ]]; then
        echo "Unsafe PAM service owner or mode: $target_file" >&2
        return 1
    fi
}

check_faillock_isolation() {
    local source_file="${project_root}/system/security/session-stack-faillock.conf"
    local target_file=/etc/security/session-stack-faillock.conf

    if [[ ! -f $target_file ]] || ! cmp --silent "$source_file" "$target_file"; then
        echo "Dedicated lock faillock configuration is missing or stale: $target_file" >&2
        return 1
    fi
    if [[ $(stat -c '%U:%G:%a' "$target_file") != root:root:644 ]]; then
        echo "Unsafe lock faillock configuration owner or mode: $target_file" >&2
        return 1
    fi
    if [[ $(stat -c '%U:%G:%a' /run/session-stack-faillock 2>/dev/null) != root:root:755 ]]; then
        echo "Dedicated lock faillock directory is missing or unsafe." >&2
        return 1
    fi
    local account tally
    account=$(id -un) || return 1
    tally="/run/session-stack-faillock/$account"
    if [[ ! -f $tally || -L $tally || ! -w $tally ||
            $(stat -c '%u:%g:%a' "$tally") != "$EUID:0:660" ]]; then
        echo "Missing or unsafe password tally for $account. Apply the lock PAM setup for this account." >&2
        return 1
    fi
}

check_hyprlock_config() {
    if [[ ! -f $hyprlock_config || ! -r $hyprlock_config ]]; then
        echo "Hyprlock recovery configuration is missing or unreadable: $hyprlock_config" >&2
        return 1
    fi
}

probe_hyprlock_args() {
    local help_output
    local probe_status=0
    local flag
    local flag_pattern
    local -a probe_args=("$@")

    help_output=$(env -u WAYLAND_DISPLAY \
            timeout --kill-after="$compositor_query_kill_after" \
            "$compositor_query_timeout" \
            hyprlock "${probe_args[@]}" --help 2>&1) || probe_status=$?
    if (( probe_status != 0 )); then
        if [[ -n $help_output ]]; then
            printf '%s\n' "$help_output" >&2
        fi
        return "$probe_status"
    fi

    for flag in "${probe_args[@]}"; do
        case "$flag" in
            --no-fade-in|--config)
                flag_pattern="(^|[[:space:]])${flag}([[:space:],=]|$)"
                if [[ ! $help_output =~ $flag_pattern ]]; then
                    echo "Hyprlock does not advertise required recovery flag: $flag" >&2
                    return 1
                fi
                ;;
        esac
    done
}

check_hyprlock_flags() {
    if ! probe_hyprlock_args --no-fade-in --config "$hyprlock_config"; then
        echo "Hyprlock recovery flag check failed or timed out." >&2
        return 1
    fi
}

check_hyprlock_pam() {
    local target_file="/etc/pam.d/hyprlock"
    local pacnew_file="/etc/pam.d/hyprlock.pacnew"
    local pam_line
    local includes_password_service=0

    if [[ -e $pacnew_file ]]; then
        echo "Warning: pending Hyprlock PAM pacnew file exists: $pacnew_file" >&2
    fi

    if [[ ! -f $target_file || ! -r $target_file ]]; then
        echo "Hyprlock PAM service is missing or unreadable: $target_file" >&2
        return 1
    fi

    while IFS= read -r pam_line || [[ -n $pam_line ]]; do
        if [[ $pam_line =~ ^[[:space:]]*auth[[:space:]]+(include|substack)[[:space:]]+session-stack-lock-password([[:space:]]|$) ]]; then
            includes_password_service=1
            break
        fi
    done <"$target_file"

    if (( ! includes_password_service )); then
        echo "Hyprlock PAM service does not include session-stack-lock-password: $target_file" >&2
        return 1
    fi
}

check_hyprlock_recovery() {
    require_command hyprlock || return 1
    check_hyprlock_config || return 1
    check_hyprlock_flags || return 1
    check_hyprlock_pam || return 1
}

# --- Compositor IPC and Hyprlock ownership helpers ---

bounded_hyprctl() {
    timeout --kill-after="$compositor_query_kill_after" \
        "$compositor_query_timeout" hyprctl "$@"
}

lock_ipc_call() {
    timeout --kill-after="$compositor_query_kill_after" \
        "$compositor_query_timeout" \
        quickshell ipc --path "$config_dir" \
            call lockPrototype "$1" 2>/dev/null
}

read_session_locked() {
    local state
    [[ -n $instance && -n ${WAYLAND_DISPLAY:-} ]] || return 1
    state=$(bounded_hyprctl locked 2>/dev/null) && [[ $state == true ]]
}

resume_lock() {
    local deadline=$((${BASH_MONOSECONDS:-$SECONDS} + 3))
    while (( ${BASH_MONOSECONDS:-$SECONDS} < deadline )); do
        if confirm_lock_state retryBiometrics retrying; then
            return 0
        fi
        sleep 0.1
    done
    echo "Could not resume authentication for $config_dir." >&2
    return 1
}

hyprlock_start_time() {
    local hyprlock_pid=$1

    awk -F') ' '{
        split($NF, fields, " ")
        if (fields[1] != "Z" && fields[1] != "X")
            print fields[20]
    }' "/proc/$hyprlock_pid/stat" 2>/dev/null
}

active_hyprlock_marker_record=

# A launcher stopped while Hyprlock still holds the lock keeps the marker, so
# sleep preparation and resume can still verify that Hyprlock.
cleanup_hyprlock_owner_marker() {
    if [[ -n ${active_hyprlock_marker_record:-} && -r $hyprlock_owner_marker \
            && $(<"$hyprlock_owner_marker") == "$active_hyprlock_marker_record" ]] \
            && ! managed_hyprlock_active; then
        unlink -- "$hyprlock_owner_marker" 2>/dev/null || true
    fi
    active_hyprlock_marker_record=
}

managed_hyprlock_active() {
    local recorded_pid
    local recorded_start

    [[ -r $hyprlock_owner_marker ]] || return 1
    read -r recorded_pid recorded_start <"$hyprlock_owner_marker"
    [[ $recorded_pid =~ ^[0-9]+$ && $recorded_start =~ ^[0-9]+$ ]] \
        || return 1
    [[ -r /proc/$recorded_pid/comm \
            && $(</proc/"$recorded_pid"/comm) == hyprlock ]] || return 1
    [[ $(hyprlock_start_time "$recorded_pid") == "$recorded_start" ]]
}

# Require local confirmation before asking a client to pause or resume.
confirm_lock_state() {
    local method=$1 expected=$2 reply
    read_session_locked || return 1
    if [[ $method == prepareForSleep ]]; then
        pause_requested=1
    fi
    reply=$(lock_ipc_call "$method") || reply=
    # The desktop may have unlocked while IPC was pending.
    read_session_locked || return 1
    if [[ -z $reply ]] && managed_hyprlock_active; then
        echo "Managed Hyprlock is secure."
        return 0
    fi
    [[ $reply == "$expected" ]] || return 1
    if [[ $method == prepareForSleep ]]; then
        echo "QuickShell secured the compositor and paused biometrics before sleep."
    else
        echo "QuickShell resumed authentication for $config_dir."
    fi
}

# --- Hyprlock managed recovery launcher ---

run_managed_hyprlock() {
    local hyprlock_pid
    local hyprlock_start
    local marker_record=
    local marker_temp
    local recovery_status
    local probe_status=0
    local start_seconds
    local -a recovery_args=(--no-fade-in)
    local -a fallback_args
    if check_hyprlock_config; then
        recovery_args+=(--config "$hyprlock_config")
    else
        echo "Warning: starting Hyprlock recovery without --config." >&2
    fi

    # A failed probe never prevents the launch: no lock client is worse than a
    # rejected flag. Timeouts skip the second probe to bound the delay.
    probe_hyprlock_args "${recovery_args[@]}" || probe_status=$?
    if (( probe_status != 0 )); then
        fallback_args=("${recovery_args[@]:1}")
        if (( probe_status != 124 && probe_status != 137 )) \
                && probe_hyprlock_args "${fallback_args[@]}"; then
            echo "Warning: Hyprlock rejected --no-fade-in; starting recovery without it." >&2
            recovery_args=("${fallback_args[@]}")
        else
            echo "Warning: Hyprlock recovery flag probe failed; attempting recovery launch anyway." >&2
        fi
    fi

    check_hyprlock_pam \
        || echo "Warning: continuing Hyprlock recovery despite PAM configuration issue." >&2

    if [[ ! -d $runtime_dir || ! -O $runtime_dir ]]; then
        exec hyprlock "${recovery_args[@]}"
    fi

    if [[ -e $hyprlock_owner_marker ]] && ! managed_hyprlock_active; then
        unlink -- "$hyprlock_owner_marker" 2>/dev/null || true
    fi

    start_seconds=$SECONDS
    hyprlock "${recovery_args[@]}" 9>&- &
    hyprlock_pid=$!
    hyprlock_start=$(hyprlock_start_time "$hyprlock_pid") || hyprlock_start=
    if [[ $hyprlock_start =~ ^[0-9]+$ ]]; then
        marker_record="$hyprlock_pid $hyprlock_start"
        marker_temp="${hyprlock_owner_marker}.new.$$"
        if { printf '%s\n' "$marker_record" >"$marker_temp" \
                && mv -T -- "$marker_temp" "$hyprlock_owner_marker"; }; then
            active_hyprlock_marker_record=$marker_record
        else
            [[ ! -e $marker_temp ]] || unlink -- "$marker_temp" 2>/dev/null || true
            echo "Could not record Hyprlock ownership in $runtime_dir." >&2
        fi
    fi

    if wait "$hyprlock_pid"; then
        recovery_status=0
    else
        recovery_status=$?
    fi
    cleanup_hyprlock_owner_marker
    if (( recovery_status != 0 )); then
        if (( SECONDS - start_seconds <= 2 )); then
            echo "Hyprlock recovery exited immediately with status $recovery_status; compositor may have refused the session lock or Hyprlock failed to initialize." >&2
        else
            echo "Hyprlock recovery exited with status $recovery_status." >&2
        fi
    fi
    return "$recovery_status"
}

start_recovery_lock() {
    if ! command -v hyprlock >/dev/null 2>&1; then
        echo "Hyprlock recovery is unavailable; the session could not be locked." >&2
        return 1
    fi

    if managed_hyprlock_active; then
        if read_session_locked; then
            echo "Managed Hyprlock is secure."
            return 0
        fi
        echo "Managed Hyprlock is running without compositor confirmation." >&2
        return 1
    fi

    echo "Starting Hyprlock recovery because the primary lock is unavailable." >&2
    run_managed_hyprlock
}

read_lock_restore_value() {
    bounded_hyprctl -j getoption misc:allow_session_lock_restore | jq -se '
        select(length == 1) | .[0] |
        if has("bool") then
            if .bool == true then 1 elif .bool == false then 0 else empty end
        else
            .int | select(. == 0 or . == 1)
        end
    '
}

set_lock_restore_value() {
    local value actual
    case "$1" in
        1) value=true ;;
        0) value=false ;;
        *) return 1 ;;
    esac

    bounded_hyprctl eval "hl.config({ misc = { allow_session_lock_restore = $value } })" \
        >/dev/null || return 1
    actual=$(read_lock_restore_value) && [[ $actual == "$1" ]]
}

preflight() {
    local command_name
    local qml_file
    local lock_source_dir="${project_root}/quickshell/session-stack-lock"
    # Set but empty means that the caller could not read the lock settings.
    local enabled_methods=${SESSION_STACK_ENABLED_METHODS-password}
    local -a required_qml_files=()

    if [[ ! $enabled_methods =~ ^(password|face|fingerprint)(,(password|face|fingerprint))*$ ]]; then
        echo "No usable authentication methods were resolved: '$enabled_methods'" >&2
        return 1
    fi

    if [[ ,$enabled_methods, != *,password,* ]]; then
        echo "Live lock requires a password fallback when biometric devices become unavailable." >&2
        return 1
    fi

    for command_name in cmp find flock hyprctl hyprlock jq mktemp quickshell sleep stat timeout; do
        require_command "$command_name" || return 1
    done

    if [[ ! -x $lid_monitor ]]; then
        echo "Session Stack lid monitor is missing or not executable: $lid_monitor" >&2
        return 1
    fi

    if [[ ! -r $SESSION_STACK_SLEEP_MONITOR ]]; then
        echo "Session Stack sleep monitor is missing: $SESSION_STACK_SLEEP_MONITOR" >&2
        return 1
    fi

    if [[ -z ${WAYLAND_DISPLAY:-} || -z $instance ]]; then
        echo "Run the Session Stack lock from the active Hyprland session." >&2
        return 1
    fi

    if [[ ! -d $runtime_dir || ! -O $runtime_dir ]]; then
        echo "Unsafe or unavailable runtime directory: $runtime_dir" >&2
        return 1
    fi

    mapfile -d '' -t required_qml_files < <(
        find -L "$lock_source_dir" -type f \
            \( -name '*.qml' -o -name '*.js' -o -name qmldir \) -printf '%P\0'
    )
    # A partial directory listing cannot verify the deployed lock.
    wait "$!" || return 1
    if (( ${#required_qml_files[@]} == 0 )); then
        echo "No Session Stack lock components were found in $lock_source_dir" >&2
        return 1
    fi

    for qml_file in "${required_qml_files[@]}"; do
        if [[ ! -f "${config_dir}/${qml_file}" ]]; then
            echo "Session Stack lock component is not deployed: ${config_dir}/${qml_file}" >&2
            return 1
        fi
        if [[ ! "${lock_source_dir}/${qml_file}" -ef "${config_dir}/${qml_file}" ]] \
                && ! cmp --silent "${lock_source_dir}/${qml_file}" \
                "${config_dir}/${qml_file}"; then
            echo "Session Stack lock component is stale: ${config_dir}/${qml_file}" >&2
            return 1
        fi
    done

    check_pam_service session-stack-lock-password || return 1
    if [[ ,$enabled_methods, == *,face,* ]]; then
        check_pam_service session-stack-lock-face || return 1
        if [[ ! -r "/var/lib/howrs/$(id -un)/faces.bin" ]]; then
            echo "Howrs enrollment is unavailable to $(id -un)." >&2
            return 1
        fi
    fi
    if [[ ,$enabled_methods, == *,fingerprint,* ]]; then
        check_pam_service session-stack-lock-fingerprint || return 1
    fi
    check_faillock_isolation || return 1
}

# --- Command dispatch ---

case "${1:-lock}" in
    --print-backend)
        select_lock_backend
        exit 0
        ;;
    --check)
        selected_backend=$(select_lock_backend)
        if [[ $selected_backend == quickshell ]]; then
            preflight
            if ! read_lock_restore_value >/dev/null; then
                echo "Could not read misc:allow_session_lock_restore." >&2
                exit 1
            fi
            check_hyprlock_recovery
        else
            for command_name in cmp flock hyprctl hyprlock stat timeout; do
                require_command "$command_name"
            done
            check_hyprlock_recovery
            check_pam_service session-stack-lock-password
            check_faillock_isolation
        fi
        echo "Session Stack production lock preflight passed with backend: $selected_backend"
        exit 0
        ;;
    --confirm-sleep)
        # Recheck the existing owner immediately before requesting sleep.
        confirm_lock_state prepareForSleep paused
        exit 0
        ;;
    --prepare-sleep)
        pause_requested=0
        cleanup_preparation() {
            local status=$?
            local reset_status
            trap - EXIT
            if (( pause_requested )); then
                reset_status=$(lock_ipc_call retryBiometrics) || reset_status=
                if [[ $reset_status != retrying ]]; then
                    echo "Could not clear the sleep pause; run session-stack resume from the same checkout." >&2
                fi
            fi
            exit "$status"
        }
        # A coordinator or logind guard owns recovery until it observes wake.
        # Only a standalone prepare-sleep should undo its own failed pause.
        if [[ ${2:-} != --defer-resume ]]; then
            trap cleanup_preparation EXIT
        fi
        trap 'exit 130' INT
        trap 'exit 143' TERM
        # Keep the persistent lock off the sleep coordinator's captured pipes.
        # Otherwise it waits for unlock even after preparation has succeeded.
        require_command systemd-cat
        systemd-cat --identifier=session-stack-lock "$script_path" lock \
            </dev/null >/dev/null 2>&1 &
        lock_launcher_pid=$!
        lock_launcher_exited=0
        lock_launcher_status=0

        deadline=$((${BASH_MONOSECONDS:-$SECONDS} + prepare_sleep_budget_seconds))
        while (( ${BASH_MONOSECONDS:-$SECONDS} < deadline )); do
            if confirm_lock_state prepareForSleep paused; then
                trap - EXIT
                exit 0
            fi

            if (( ! lock_launcher_exited )) && ! kill -0 "$lock_launcher_pid" 2>/dev/null; then
                lock_launcher_exited=1
                if wait "$lock_launcher_pid"; then
                    lock_launcher_status=0
                else
                    lock_launcher_status=$?
                fi
                if (( lock_launcher_status != 0 )); then
                    echo "Lock launcher exited with status ${lock_launcher_status} before securing the session; inspect journalctl -t session-stack-lock." >&2
                    exit 1
                fi
            fi
            sleep 0.1
        done

        echo "No lock client reported both compositor security and biometric shutdown within ${prepare_sleep_budget_seconds}s." >&2
        exit 1
        ;;
    --resume)
        resume_lock
        exit 0
        ;;
    lock)
        ;;
    *)
        echo "Usage: $0 [lock|--check|--prepare-sleep|--confirm-sleep|--resume|--print-backend]" >&2
        exit 2
        ;;
esac

# --- Primary QuickShell lock lifecycle ---

# A lock request that cannot use QuickShell must still reach Hyprlock.
recover_and_exit() {
    local status=0
    start_recovery_lock || status=$?
    exit "$status"
}

for command_name in flock hyprctl hyprlock timeout; do
    require_command "$command_name" || recover_and_exit
done
if [[ ! -d $runtime_dir || ! -O $runtime_dir ]]; then
    echo "Unsafe or unavailable runtime directory: $runtime_dir" >&2
    recover_and_exit
fi

if ! exec 9>"$session_prefix-lock-launcher.lock"; then
    echo "Could not open the lock launcher file in $runtime_dir." >&2
    recover_and_exit
fi
# The monotonic clock stops during suspend; $SECONDS follows the wall clock,
# so a request queued by the lid would give up on its first check after resume.
launcher_deadline=$((${BASH_MONOSECONDS:-$SECONDS} + launcher_wait_seconds))
until flock --nonblock 9; do
    # Another launcher counts as success only once the session is locked.
    if read_session_locked; then
        echo "Session Stack lock launcher is already active."
        exit 0
    fi
    if (( ${BASH_MONOSECONDS:-$SECONDS} >= launcher_deadline )); then
        echo "Another process holds the lock launcher, but the session is not locked." >&2
        recover_and_exit
    fi
    sleep 0.1
done

# QuickShell does not hold the launcher file, so it can outlive its launcher.
if read_session_locked && status=$(lock_ipc_call status) && [[ $status == secure ]]; then
    echo "QuickShell already owns the session lock."
    exit 0
fi

if managed_hyprlock_active; then
    recover_and_exit
fi

selected_backend=$(select_lock_backend)
if [[ $selected_backend == managed-hyprlock ]]; then
    echo "Session Stack lock policy selected managed Hyprlock."
    recover_and_exit
fi

if [[ ${SESSION_STACK_RESOLVE_METHODS:-} == 1 ]]; then
    SESSION_STACK_ENABLED_METHODS=$(python3 "$script_dir/lock-settings.py") || recover_and_exit
    export SESSION_STACK_ENABLED_METHODS
fi
preflight || recover_and_exit
check_hyprlock_recovery \
    || echo "Warning: Hyprlock recovery preflight failed; continuing with QuickShell lock." >&2

if ! original_restore=$(read_lock_restore_value); then
    echo "Could not read misc:allow_session_lock_restore." >&2
    recover_and_exit
fi
if ! marker_dir=$(mktemp -d --tmpdir="$runtime_dir" session-stack-lock.XXXXXX); then
    echo "Could not create the unlock marker directory in $runtime_dir." >&2
    recover_and_exit
fi
unlock_marker="$marker_dir/unlocked"
restore_pending=0

cleanup() {
    local cleanup_status=$?

    cleanup_hyprlock_owner_marker

    if (( restore_pending )); then
        if ! set_lock_restore_value "$original_restore"; then
            echo "Could not restore misc:allow_session_lock_restore=$original_restore" >&2
            cleanup_status=1
        fi
    fi

    if [[ $marker_dir == "$runtime_dir"/session-stack-lock.* ]]; then
        [[ ! -e $unlock_marker ]] || unlink -- "$unlock_marker"
        rmdir -- "$marker_dir" 2>/dev/null || true
    fi

    exit "$cleanup_status"
}
trap cleanup EXIT

echo "Enabling guarded session-lock recovery."
restore_pending=1
if ! set_lock_restore_value 1; then
    echo "Could not enable guarded session-lock recovery." >&2
    recover_and_exit
fi

# Closing fd 9 keeps QuickShell's helpers from holding the launcher file after
# a crash, which would block every later lock request.
set +e
env \
    SESSION_STACK_LOCK_MODE=lock \
    SESSION_STACK_LOCK_ACK=I_HAVE_TTY_RECOVERY \
    SESSION_STACK_UNLOCK_MARKER="$unlock_marker" \
    quickshell --no-duplicate --path "$config_dir" 9>&-
quickshell_status=$?
set -e

if [[ -f $unlock_marker ]]; then
    echo "QuickShell explicitly released the compositor lock."
    if [[ $quickshell_status -ne 0 ]]; then
        echo "QuickShell exited with status $quickshell_status after explicit unlock." >&2
        exit 1
    fi
    exit 0
fi

echo "QuickShell exited without an unlock marker; starting hyprlock recovery." >&2
set +e
run_managed_hyprlock
set -e

if [[ $quickshell_status -ne 0 ]]; then
    echo "QuickShell exited with status $quickshell_status." >&2
fi

exit 1
