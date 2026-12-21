#!/usr/bin/env bash
# A stalled IPC reply must not trigger a second reload.
set -euo pipefail

project_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
test_root=$(mktemp -d)
trap 'rm -rf -- "$test_root"' EXIT

guard_source="$project_root/scripts/session-stack-display-guard.sh"

run_case() {
    local name=$1 reload_secs=$2 restores=$3 wedged=${4:-no}
    local case_dir="$test_root/$name"

    mkdir -p "$case_dir/bin"
    # Shorten the reload and recovery timeouts for the slow cases.
    sed -e 's/^hyprctl_reload_timeout=.*/hyprctl_reload_timeout=1/' \
        -e 's/^restore_budget_seconds=.*/restore_budget_seconds=10/' \
        -e "s#^lid_monitor=.*#lid_monitor=\"$case_dir/bin/session-stack-lid-monitor\"#" \
        "$guard_source" >"$case_dir/guard.sh"
    chmod +x "$case_dir/guard.sh"

    printf '#!/usr/bin/env bash\necho open\n' >"$case_dir/bin/session-stack-lid-monitor"

    {
        printf '#!/usr/bin/env bash\n'
        printf 'case_dir=%q\nreload_secs=%q\nrestores=%q\nwedged=%q\n' \
            "$case_dir" "$reload_secs" "$restores" "$wedged"
        cat <<'STUB'
case "$*" in
*reload*)
    echo reload >>"$case_dir/reloads"
    : >"$case_dir/busy"
    # Hyprland keeps reloading after hyprctl times out.
    setsid bash -c '
        sleep "$1"
        [[ $3 == yes ]] && : >"$2/restored"
        rm -f "$2/busy"
    ' _ "$reload_secs" "$case_dir" "$restores" </dev/null >/dev/null 2>&1 &
    sleep "$reload_secs"
    exit 0
    ;;
*monitors*)
    # Simulate unresponsive IPC during a reload.
    if [[ -e "$case_dir/busy" || $wedged == yes ]]; then
        sleep 30
        exit 0
    fi
    if [[ $wedged == malformed && ! -e "$case_dir/restored" ]]; then
        echo '[{"name":"eDP-1"}]'
    elif [[ -e "$case_dir/restored" ]]; then
        echo '[{"name":"eDP-1","disabled":false},{"name":"DP-7","disabled":false}]'
    else
        echo '[{"name":"eDP-1","disabled":true},{"name":"DP-7","disabled":false}]'
    fi
    exit 0
    ;;
*dpms*) exit 0 ;;
esac
STUB
    } >"$case_dir/bin/hyprctl"
    chmod +x "$case_dir/bin/hyprctl" "$case_dir/bin/session-stack-lid-monitor"

    PATH="$case_dir/bin:$PATH" timeout 120 "$case_dir/guard.sh" "$case_dir/session" >"$case_dir/log" 2>&1 || true
    printf '%s' "$case_dir"
}

assert_case() {
    local name=$1 expected_phrase=$2 expected_reloads=$3 case_dir=$4
    local reloads=0

    [[ -e "$case_dir/reloads" ]] && reloads=$(wc -l <"$case_dir/reloads")

    grep -Fq "$expected_phrase" "$case_dir/log" || {
        printf 'FAIL: %s did not report "%s":\n%s\n' \
            "$name" "$expected_phrase" "$(cat "$case_dir/log")" >&2
        exit 1
    }
    (( reloads == expected_reloads )) || {
        printf 'FAIL: %s issued %d reload(s), expected %d:\n%s\n' \
            "$name" "$reloads" "$expected_reloads" "$(cat "$case_dir/log")" >&2
        exit 1
    }
}

# A reload that answers within its budget needs exactly one attempt.
assert_case prompt_reload 'internal output restored after 1 reload attempt(s)' 1 \
    "$(run_case prompt_reload 0 yes)"

# A missing disabled flag cannot prove the screen is usable.
assert_case malformed 'internal output restored after 1 reload attempt(s)' 1 \
    "$(run_case malformed 0 yes malformed)"

# Only one reload should run even when hyprctl times out.
assert_case stalled_reload 'internal output restored after 1 reload attempt(s)' 1 \
    "$(run_case stalled_reload 3 yes)"

# Stop after five attempts if the panel stays disabled.
assert_case unrecoverable_panel 'could not restore the internal output after 5 reload attempts' 5 \
    "$(run_case unrecoverable_panel 0 no)"

# Try one reload if monitor queries never return.
assert_case wedged_ipc 'could not restore the internal output within 10s' 1 \
    "$(run_case wedged_ipc 1 no yes)"

printf 'Display guard reload tests passed.\n'
