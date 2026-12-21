#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
project_root=$(cd -- "$script_dir/../.." && pwd)
test_root=$(mktemp -d --tmpdir session-stack-greeter-test.XXXXXX)

cleanup() {
    local status=$?
    trap - EXIT
    if [[ $test_root == /tmp/session-stack-greeter-test.* ]]; then
        chmod -R u+w "$test_root" 2>/dev/null || true
        rm -rf -- "$test_root"
    fi
    exit "$status"
}
trap cleanup EXIT

mkdir -p "$test_root/etc/greetd" "$test_root/etc/pam.d" \
    "$test_root/local-share" "$test_root/local-lib"
# Use one disposable /etc mount so the PAM replacement is a real rename.
printf 'root:x:0:0:root:/root:/bin/bash\noperator:x:1000:1000:Operator:/home/operator:/bin/bash\n' >"$test_root/etc/passwd"
printf 'root:x:0:\noperator:x:1000:\n' >"$test_root/etc/group"
pam_storage="$test_root/etc/session-stack-greeter"
pam_backup="$pam_storage/greetd.pam.original"
legacy_backup="$test_root/etc/pam.d/greetd.pre-session-stack-greeter"
cp -- "$project_root/system/greetd/hyprland-regreet.lua" \
    "$test_root/etc/greetd/hyprland.lua"
cp -- "$project_root/system/pam.d/greetd-recovery" \
    "$test_root/etc/pam.d/greetd"
cp -- "$project_root/tests/pam.d/system-local-login" \
    "$test_root/etc/pam.d/system-local-login"

run_isolated() {
    local extra_mounts=()
    if [[ -n ${test_project_override:-} ]]; then
        extra_mounts+=(--ro-bind "$test_project_override" "$project_root")
    fi
    if [[ -n ${test_source_config:-} ]]; then
        extra_mounts+=(--ro-bind "$test_source_config"
            "$project_root/quickshell/session-stack-greeter")
    fi
    if [[ -n ${test_policy:-} ]]; then
        extra_mounts+=(--ro-bind "$test_policy" /usr/local/share/session-stack-greeter/current/auth-policy)
    fi
    # The fixture account exists only in this namespace. Never ask the
    # host fingerprint service about it when staging the account inventory.
    if [[ -x /usr/bin/fprintd-list ]]; then
        extra_mounts+=(--ro-bind /usr/bin/true /usr/bin/fprintd-list)
    fi
    bwrap \
        --unshare-user \
        --uid 0 \
        --gid 0 \
        --ro-bind / / \
        --proc /proc \
        --dev /dev \
        --tmpfs /run \
        --unsetenv DBUS_SYSTEM_BUS_ADDRESS \
        --unsetenv DBUS_SESSION_BUS_ADDRESS \
        --bind "$test_root/etc" /etc \
        --bind "$test_root/local-share" /usr/local/share \
        --bind "$test_root/local-lib" /usr/local/lib \
        "${extra_mounts[@]}" \
        --chdir "$project_root" \
        "$@"
}

# Run as namespace root so the helper's account checks actually execute.
# An invalid selector prevents a real scan even if the lookup succeeds.
mkdir -p "$test_root/local-lib/account-bin"
cat >"$test_root/local-lib/account-bin/getent" <<'SH'
#!/bin/bash
printf '%s\n' "$@" >/usr/local/lib/lookup-args
SH
chmod +x "$test_root/local-lib/account-bin/getent"
lookup_account() {
    run_isolated env PATH=/usr/local/lib/account-bin:/usr/bin \
        ./scripts/authenticate-greeter-biometric.sh invalid-selector "$1"
}
if lookup_account '-operator'; then exit 1; fi
[[ ! -e $test_root/local-lib/lookup-args ]]
if lookup_account operator; then exit 1; fi
printf '%s\n' passwd -- operator | cmp - "$test_root/local-lib/lookup-args"

# Removing the lock services must preserve either kind of PAM dependency.
password_service=session-stack-lock-password
pam_dir="$test_root/etc/pam.d"
cp -- "$project_root/system/pam.d/$password_service" "$pam_dir/$password_service"
for control in include substack; do
    printf '  auth\t%s  %s  # recovery\n' "$control" "$password_service" >"$pam_dir/hyprlock"
    if run_isolated ./scripts/manage-quickshell-lock-pam.sh remove >"$test_root/remove.log" 2>&1; then
        echo "Removed a service still used by Hyprlock via $control." >&2
        exit 1
    fi
    grep -Fq 'Refusing to remove:' "$test_root/remove.log"
    cmp --silent "$project_root/system/pam.d/$password_service" "$pam_dir/$password_service"
done
printf '# auth include %s\nauth substack %s-other\n' "$password_service" "$password_service" >"$pam_dir/hyprlock"
run_isolated ./scripts/manage-quickshell-lock-pam.sh remove >/dev/null
[[ ! -e $pam_dir/$password_service ]]
rm -- "$pam_dir/hyprlock"

run_isolated ./scripts/manage-greeter.sh stage >/dev/null
run_isolated ./scripts/manage-greeter.sh status >/dev/null

# An incompatible greeter must exit before changing user-manager state or launching QML.
mkdir -p "$test_root/local-lib/compat-bin"
cat >"$test_root/local-lib/compat-bin/id" <<'SH'
#!/bin/bash
echo greeter
SH
cat >"$test_root/local-lib/compat-bin/quickshell" <<'SH'
#!/bin/bash
if [[ $1 == --private-check-compat ]]; then
    if [[ $COMPAT_TEST_MODE == hang ]]; then exec sleep 60; fi
    exit 1
fi
touch /usr/local/lib/unsafe-greeter-launch
exit 2
SH
cat >"$test_root/local-lib/compat-bin/systemctl" <<'SH'
#!/bin/bash
touch /usr/local/lib/unsafe-greeter-launch
exit 2
SH
chmod +x "$test_root/local-lib/compat-bin/"*
python3 - "$test_root/local-lib/test-greetd.sock" <<'PY'
import socket
import sys
with socket.socket(socket.AF_UNIX) as server:
    server.bind(sys.argv[1])
PY
for compatibility_mode in mismatch hang; do
    if run_isolated env \
            PATH=/usr/local/lib/compat-bin:/usr/bin \
            GREETD_SOCK=/usr/local/lib/test-greetd.sock \
            COMPAT_TEST_MODE="$compatibility_mode" \
            timeout --kill-after=1 4 ./scripts/launch-greeter.sh \
            >"$test_root/greeter-compat.log" 2>&1; then
        echo 'Greeter accepted an incompatible QuickShell.' >&2
        exit 1
    fi
    [[ ! -e $test_root/local-lib/unsafe-greeter-launch ]]
    grep -q 'Qt compatibility check failed' "$test_root/greeter-compat.log"
done

# Only an explicit retry with saved selection may reopen the greeter.
cat >"$test_root/local-lib/compat-bin/quickshell" <<'SH'
#!/bin/bash
if [[ $1 == --private-check-compat ]]; then exit 0; fi
if [[ -s $SESSION_STACK_RETRY_FILE ]]; then
    [[ $(cat "$SESSION_STACK_RETRY_FILE") == selection ]] || exit 3
    touch /usr/local/lib/retried
    exit 0
fi
if [[ $TEST_EXIT != empty ]]; then
    echo selection > "$SESSION_STACK_RETRY_FILE"
fi
exit "${TEST_EXIT/empty/42}"
SH
printf '#!/bin/sh\nexit 0\n' >"$test_root/local-lib/compat-bin/systemctl"
for outcome in 1 empty 42; do
    result=0
    run_isolated env \
        PATH=/usr/local/lib/compat-bin:/usr/bin \
        GREETD_SOCK=/usr/local/lib/test-greetd.sock \
        XDG_RUNTIME_DIR=/usr/local/lib TEST_EXIT="$outcome" \
        timeout 4 ./scripts/launch-greeter.sh || result=$?
    if [[ $outcome == 42 ]]; then
        [[ $result == 0 && -e $test_root/local-lib/retried ]]
    else
        [[ $result == "${outcome/empty/42}" && ! -e $test_root/local-lib/retried ]]
    fi
    [[ -z $(find "$test_root/local-lib/state" -name 'retry.*' -print -quit) ]]
done

current_link="$test_root/local-share/session-stack-greeter/current"
cp -a -- "$project_root/quickshell/session-stack-greeter" \
    "$test_root/source-config"
chmod u+w "$test_root/source-config/shell.qml"
printf '\n' >> "$test_root/source-config/shell.qml"
if test_source_config="$test_root/source-config" run_isolated \
        ./scripts/manage-greeter.sh status >/dev/null; then
    echo "Greeter status accepted unstaged source QML." >&2
    exit 1
fi

active_release=$(readlink -f -- "$current_link")
cp -a -- "$active_release" \
    "$test_root/local-share/session-stack-greeter/releases/wrong-release"
ln -sfn releases/wrong-release "$current_link"
if run_isolated ./scripts/manage-greeter.sh status >/dev/null; then
    echo "Greeter status accepted the wrong active release name." >&2
    exit 1
fi
run_isolated ./scripts/manage-greeter.sh stage >/dev/null
run_isolated ./scripts/manage-greeter.sh status >/dev/null

run_isolated chmod u+w \
    /usr/local/share/session-stack-greeter/current/shell.qml
run_isolated truncate -s 0 \
    /usr/local/share/session-stack-greeter/current/shell.qml
if run_isolated ./scripts/manage-greeter.sh status >/dev/null; then
    echo "Greeter status accepted a truncated current/shell.qml." >&2
    exit 1
fi
run_isolated ./scripts/manage-greeter.sh stage >/dev/null
run_isolated ./scripts/manage-greeter.sh status >/dev/null

[[ -L $current_link && -r $current_link/shell.qml ]]
[[ -x $test_root/local-lib/session-stack-greeter/launch-greeter ]]
[[ -x $test_root/local-lib/session-stack-greeter/authenticate-biometric ]]
[[ $(run_isolated stat -c '%U:%G:%a' \
    /usr/local/lib/session-stack-greeter/pam_session_stack_greeter.so) \
    == root:root:644 ]]
[[ $(run_isolated stat -c '%U:%G:%a' \
    /usr/local/lib/session-stack-greeter/pam_session_stack_greeter.manifest) \
    == root:root:644 ]]
[[ -z $(find -L "$current_link" -perm /022 -print -quit) ]]

# Staging failures must leave the shared launcher, helper, PAM module, manifest
# and release pointer exactly as they were, and leave no scratch behind.
lib_dir="$test_root/local-lib/session-stack-greeter"
release_root="$test_root/local-share/session-stack-greeter/releases"
mkdir -p "$test_root/local-lib/fault-cc" "$test_root/local-lib/fault-mv"
printf '#!/bin/sh\necho "injected cc failure" >&2\nexit 1\n' \
    >"$test_root/local-lib/fault-cc/cc"
cat >"$test_root/local-lib/fault-mv/mv" <<'SH'
#!/bin/bash
for last_argument; do :; done
if [[ -n ${FAIL_MV_TARGET:-} && $last_argument == "$FAIL_MV_TARGET" ]]; then
    echo "injected mv failure: $last_argument" >&2
    exit 1
fi
exec /usr/bin/mv "$@"
SH
chmod +x "$test_root/local-lib/fault-cc/cc" "$test_root/local-lib/fault-mv/mv"

shared_state() {
    local name
    for name in launch-greeter authenticate-biometric \
            pam_session_stack_greeter.so pam_session_stack_greeter.manifest; do
        sha256sum <"$lib_dir/$name"
    done
    readlink "$current_link"
    ls -A "$release_root"
}
assert_no_scratch() {
    [[ -z $(find "$test_root/etc" -name '.work.*' -print -quit) ]]
    [[ -z $(find "$test_root/local-share" "$test_root/local-lib" \
        \( -name '.stage.*' -o -name '.stage-work.*' -o -name '.txn.*' \
        -o -name '.current.*' -o -name '.launch-greeter.*' \) -print -quit) ]]
}

# A changed launcher, helper and QML tree, so a leaked replacement is visible.
test_project_override="$test_root/changed-project"
mkdir -p "$test_project_override"
cp -a -- "$project_root"/{quickshell,scripts,system,src,greeter.toml} \
    "$test_project_override/"
chmod u+w "$test_project_override/scripts/launch-greeter.sh" \
    "$test_project_override/scripts/authenticate-greeter-biometric.sh" \
    "$test_project_override/quickshell/session-stack-greeter/shell.qml"
printf '# staged change\n' >>"$test_project_override/scripts/launch-greeter.sh"
printf '# staged change\n' \
    >>"$test_project_override/scripts/authenticate-greeter-biometric.sh"
printf '\n' >>"$test_project_override/quickshell/session-stack-greeter/shell.qml"
state_before=$(shared_state)
if run_isolated env PATH=/usr/local/lib/fault-cc:/usr/bin \
        ./scripts/manage-greeter.sh stage >"$test_root/fault.log" 2>&1; then
    echo "Staging succeeded although the PAM module build failed." >&2
    exit 1
fi
[[ $(shared_state) == "$state_before" ]]
assert_no_scratch
for failing_target in \
        /usr/local/lib/session-stack-greeter/pam_session_stack_greeter.so \
        /usr/local/lib/session-stack-greeter/pam_session_stack_greeter.manifest \
        /usr/local/share/session-stack-greeter/current; do
    if run_isolated env PATH=/usr/local/lib/fault-mv:/usr/bin \
            FAIL_MV_TARGET="$failing_target" \
            ./scripts/manage-greeter.sh stage >"$test_root/fault.log" 2>&1; then
        echo "Staging succeeded despite a failed swap of $failing_target." >&2
        exit 1
    fi
    grep -Fq "Restored the previous state." "$test_root/fault.log" || { cat "$test_root/fault.log"; exit 1; }
    [[ $(shared_state) == "$state_before" ]]
    assert_no_scratch
done
test_project_override=""
run_isolated ./scripts/manage-greeter.sh status >/dev/null

# Concurrent mutating commands are refused, not interleaved.
if run_isolated flock /usr/local/lib/session-stack-greeter/.manage.lock \
        ./scripts/manage-greeter.sh stage >"$test_root/fault.log" 2>&1; then
    echo "Staging ran while another operation held the lock." >&2
    exit 1
fi
grep -Fq 'Another manage-greeter.sh operation is running.' "$test_root/fault.log"
[[ $(shared_state) == "$state_before" ]]

run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
cmp --silent "$project_root/system/greetd/hyprland-session-stack.lua" \
    "$test_root/etc/greetd/hyprland.lua"
cmp --silent "$project_root/system/greetd/hyprland-regreet.lua" \
    "$test_root/etc/greetd/hyprland.lua.pre-session-stack-greeter"
cmp --silent "$project_root/system/pam.d/greetd-session-stack" \
    "$test_root/etc/pam.d/greetd"
cmp --silent "$project_root/system/pam.d/greetd-recovery" \
    "$pam_backup"
[[ ! -e $legacy_backup && $(stat -c %a "$pam_storage") == 700 ]]
run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
cmp --silent "$project_root/system/greetd/hyprland-regreet.lua" \
    "$test_root/etc/greetd/hyprland.lua.pre-session-stack-greeter"
cmp --silent "$project_root/system/pam.d/greetd-recovery" \
    "$pam_backup"

run_isolated env TMPDIR=/usr/local/lib/session-stack-greeter \
    cc -std=c17 -fPIC -shared -Wall -Wextra -Werror \
    tests/pam-password-fixture.c -lpam \
    -o /usr/local/lib/session-stack-greeter/pam_password_fixture.so
run_isolated env TMPDIR=/usr/local/lib/session-stack-greeter \
    cc -std=c17 -D_GNU_SOURCE -Wall -Wextra -Werror \
    tests/pam-selector-conversation.c -lpam \
    -o /usr/local/lib/session-stack-greeter/test-pam-conversation
run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
    session-stack-greeter:password:v1 2 operator
run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
    session-stack-greeter:password:v1 2 operator reject

# Invalid policy must reject the request before the first prompt. Staging
# uses a disposable mount, so hide the real fixture policy for the missing case.
policy_path="$current_link/auth-policy"
chmod u+w "$current_link/"
mv "$policy_path" "$test_root/policy.saved"
run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
    session-stack-greeter:password:v1 0 operator reject
mv "$test_root/policy.saved" "$policy_path"
chmod 0555 "$current_link/"
test_policy="$test_root/policy"
printf 'password\n' >"$test_policy"
chmod 0666 "$test_policy"
run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
    session-stack-greeter:password:v1 0 operator reject
for invalid in '' 'password\nmalformed\n' 'password\nface \n' 'password\nfingerprint a b\n'; do
    chmod 0644 "$test_policy"
    printf '%b' "$invalid" >"$test_policy"
    chmod 0444 "$test_policy"
    run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
        session-stack-greeter:password:v1 0 operator reject
done
rm "$test_policy"

# Override only the inventory for tests of enrolled accounts.
test_policy="$test_root/policy"
printf 'password\nface operator\nfingerprint operator\n' >"$test_policy"
chmod 0444 "$test_policy"
# A biometric miss returns to method selection within the same conversation.
run_isolated cp -- /usr/bin/false \
    /usr/local/lib/session-stack-greeter/authenticate-biometric
run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
    session-stack-greeter:fingerprint:v1 3 operator

# Successful biometrics must skip the password stack.
run_isolated cp -- /usr/bin/true \
    /usr/local/lib/session-stack-greeter/authenticate-biometric
run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
    session-stack-greeter:fingerprint:v1 1 operator
run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
    session-stack-greeter:face:v1 1 operator

# A valid helper cannot authorize a disabled method or a different account.
chmod 0644 "$test_policy"
printf 'fingerprint operator\nface other\n' >"$test_policy"
chmod 0444 "$test_policy"
for method in password face unknown; do
    run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
        "session-stack-greeter:$method:v1" 1 operator reject
done
run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
    session-stack-greeter:fingerprint:v1 1 operator
test_policy=""
# Stage the explicit password-only profile, then reject a profile with no methods.
test_project_override="$test_root/password-only-project"
mkdir -p "$test_project_override"
cp -a -- "$project_root"/{quickshell,scripts,system,src,greeter.toml} "$test_project_override/"
cat > "$test_project_override/greeter.local.toml" <<'TOML'
[authentication]
password = true
face = "off"
fingerprint = "off"
TOML
run_isolated ./scripts/manage-greeter.sh stage >/dev/null
run_isolated ./scripts/manage-greeter.sh status >/dev/null
for expected in 'passwordAuthenticationEnabled: true' \
        'faceAuthenticationEnabled: false' 'fingerprintAuthenticationEnabled: false'; do
    grep -Fq "$expected" "$current_link/GeneratedSystemData.qml"
done
printf 'password\n' | cmp - "$current_link/auth-policy"
run_isolated /usr/local/lib/session-stack-greeter/test-pam-conversation \
    session-stack-greeter:fingerprint:v1 1 operator reject
password_only_release=$(readlink "$current_link")
sed -i 's/password = true/password = false/' "$test_project_override/greeter.local.toml"
if run_isolated ./scripts/manage-greeter.sh stage >"$test_root/invalid-config.log" 2>&1; then
    echo "Staging accepted a profile with no authentication methods." >&2
    exit 1
fi
grep -Fq 'At least one authentication method must be enabled' "$test_root/invalid-config.log"
[[ $(readlink "$current_link") == "$password_only_release" ]]
test_project_override=""

cp -- "$test_root/etc/greetd/config.toml" "$test_root/etc/greetd/config.toml.pre-session-stack-greeter"
run_isolated ./scripts/manage-greeter.sh rollback >"$test_root/rollback.log"
[[ $(grep -Fxc 'Restored the pre-Session-Stack greetd configuration.' "$test_root/rollback.log") == 1 ]]
grep -Fxq 'Restored the original Hyprland greeter configuration.' "$test_root/rollback.log"
rm -- "$test_root/etc/greetd/config.toml.pre-session-stack-greeter"
cmp --silent "$project_root/system/greetd/hyprland-regreet.lua" \
    "$test_root/etc/greetd/hyprland.lua"
cmp --silent "$project_root/system/pam.d/greetd-recovery" \
    "$test_root/etc/pam.d/greetd"

candidate_lua="$project_root/system/greetd/hyprland-session-stack.lua"
recovery_lua="$project_root/system/greetd/hyprland-regreet.lua"
candidate_pam="$project_root/system/pam.d/greetd-session-stack"
recovery_pam="$project_root/system/pam.d/greetd-recovery"
lua_live="$test_root/etc/greetd/hyprland.lua"
lua_backup="$lua_live.pre-session-stack-greeter"
pam_live="$test_root/etc/pam.d/greetd"
originals="$test_root/local-share/session-stack-greeter/originals"
assert_rolled_back() {
    cmp --silent "$1" "$lua_live"
    cmp --silent "$2" "$pam_live"
}
assert_activated() {
    cmp --silent "$candidate_lua" "$lua_live"
    cmp --silent "$candidate_pam" "$pam_live"
}

# A legacy installation must still roll back to its actual original. Simulate
# scratch left by a killed manager without touching unrelated PAM files.
mv -- "$pam_backup" "$legacy_backup"
printf '\n# saved local policy\n' >>"$legacy_backup"
cp -- "$legacy_backup" "$test_root/saved-pam"
cp -- "$candidate_pam" "$pam_live"
touch "$pam_storage/.work.123456" "$test_root/etc/pam.d/.greetd.abcdef"
run_isolated ./scripts/manage-greeter.sh rollback >/dev/null
cmp --silent "$test_root/saved-pam" "$pam_live"
cmp --silent "$test_root/saved-pam" "$pam_backup"
[[ ! -e $legacy_backup && -f $test_root/etc/pam.d/.greetd.abcdef ]]
assert_no_scratch
rm -- "$test_root/etc/pam.d/.greetd.abcdef"
cp -- "$recovery_pam" "$legacy_backup"
if run_isolated ./scripts/manage-greeter.sh rollback >"$test_root/fault.log" 2>&1; then
    echo "Rollback accepted conflicting PAM originals." >&2
    exit 1
fi
grep -Fq 'Conflicting PAM originals' "$test_root/fault.log"
cmp --silent "$recovery_pam" "$legacy_backup"
cmp --silent "$test_root/saved-pam" "$pam_backup"
cmp --silent "$test_root/saved-pam" "$pam_live"
cp -- "$recovery_pam" "$pam_backup"
run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
[[ ! -e $legacy_backup ]]
run_isolated ./scripts/manage-greeter.sh rollback >/dev/null

# A failed compositor-config swap must put the previous PAM policy back, so the
# recovery greeter never meets the selector PAM stack or vice versa.
assert_rolled_back "$recovery_lua" "$recovery_pam"
mkdir -p "$test_root/local-lib/fault-cp"
cat >"$test_root/local-lib/fault-cp/cp" <<'SH'
#!/bin/bash
if [[ ${3:-} == "$FAIL_SNAPSHOT" && ${4:-} == */.txn.*/* ]]; then
    echo "injected snapshot failure: $3" >&2
    exit 1
fi
exec /usr/bin/cp "$@"
SH
chmod +x "$test_root/local-lib/fault-cp/cp"
for target in /etc/pam.d/greetd /etc/greetd/hyprland.lua; do
    if run_isolated env PATH=/usr/local/lib/fault-cp:/usr/bin FAIL_SNAPSHOT="$target" \
            ./scripts/manage-greeter.sh activate --recovery-ready >"$test_root/fault.log" 2>&1; then
        echo "Activation succeeded despite a failed snapshot of $target." >&2
        exit 1
    fi
    grep -Fq "injected snapshot failure: $target" "$test_root/fault.log"
    assert_rolled_back "$recovery_lua" "$recovery_pam"
    assert_no_scratch
done

if run_isolated env PATH=/usr/local/lib/fault-mv:/usr/bin \
        FAIL_MV_TARGET=/etc/greetd/hyprland.lua \
        ./scripts/manage-greeter.sh activate --recovery-ready \
        >"$test_root/fault.log" 2>&1; then
    echo "Activation succeeded despite a failed greetd config swap." >&2
    exit 1
fi
grep -Fq 'Restored the previous state.' "$test_root/fault.log"
assert_rolled_back "$recovery_lua" "$recovery_pam"
assert_no_scratch
[[ -z $(find "$test_root/etc/greetd" "$test_root/etc/pam.d" \
    -name '.*.??????*' -print -quit) ]]

# A failed rollback of the PAM policy keeps the candidate pair consistent.
run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
assert_activated
if run_isolated env PATH=/usr/local/lib/fault-mv:/usr/bin \
        FAIL_MV_TARGET=/etc/pam.d/greetd \
        ./scripts/manage-greeter.sh rollback >"$test_root/fault.log" 2>&1; then
    echo "Rollback succeeded despite a failed PAM swap." >&2
    exit 1
fi
assert_activated
run_isolated ./scripts/manage-greeter.sh rollback >/dev/null
assert_rolled_back "$recovery_lua" "$recovery_pam"

# When /etc/greetd/hyprland.lua is initially absent, repeated activations must
# not record the first candidate as the original, across several cycles.
rm -f -- "$lua_live" "$lua_backup"
for _ in 1 2; do
    run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
    run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
    assert_activated
    [[ ! -e $lua_backup && -f $originals/greetd-hyprland.lua.absent ]]
    run_isolated ./scripts/manage-greeter.sh rollback >/dev/null
    assert_rolled_back "$recovery_lua" "$recovery_pam"
done

# An administrator file that appears after an absent original is recorded.
printf -- '-- admin config\n' >"$lua_live"
run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
[[ $(cat "$lua_backup") == '-- admin config' ]]
[[ ! -e $originals/greetd-hyprland.lua.absent ]]
run_isolated ./scripts/manage-greeter.sh rollback >/dev/null
[[ $(cat "$lua_live") == '-- admin config' ]]
cp -- "$recovery_lua" "$lua_live"
cp -- "$recovery_lua" "$lua_backup"

# A backup holding the candidate (left by older releases) is never restored.
cp -- "$candidate_lua" "$lua_backup"
cp -- "$candidate_lua" "$lua_live"
cp -- "$candidate_pam" "$pam_live"
run_isolated ./scripts/manage-greeter.sh rollback >"$test_root/rollback.log" 2>&1
grep -Fq 'holds the Session Stack candidate' "$test_root/rollback.log"
assert_rolled_back "$recovery_lua" "$recovery_pam"
cp -- "$recovery_lua" "$lua_backup"

# An initially absent PAM policy is recorded and rolls back to recovery PAM.
rm -f -- "$pam_live" "$pam_backup"
run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
[[ ! -e $pam_backup && -f $originals/pam-greetd.absent ]]
[[ -z $(find "$test_root/etc/pam.d" -name '*absent*' -print -quit) ]]
run_isolated ./scripts/manage-greeter.sh rollback >/dev/null
assert_rolled_back "$recovery_lua" "$recovery_pam"
assert_no_scratch

# Upgrading a selector installed when no local PAM policy existed must not
# mistake the old packaged rules for an administrator's original.
sed 's/ignore=ignore default=die/default=ignore/' "$candidate_pam" >"$test_root/old-pam"
cp -- "$test_root/old-pam" "$pam_live"
cp -- "$candidate_lua" "$lua_live"
test_project_override="$test_root/changed-project"
state_before=$(shared_state)
if run_isolated ./scripts/manage-greeter.sh stage >"$test_root/fault.log" 2>&1; then
    echo "Staging accepted obsolete selector controls." >&2
    exit 1
fi
grep -Fq 'needs the new PAM controls' "$test_root/fault.log"
for target in /etc/pam.d/greetd /etc/greetd/hyprland.lua; do
    if run_isolated env PATH=/usr/local/lib/fault-mv:/usr/bin FAIL_MV_TARGET="$target" \
            ./scripts/manage-greeter.sh activate --recovery-ready >"$test_root/fault.log" 2>&1; then
        echo "Selector upgrade ignored a failed replacement of $target." >&2
        exit 1
    fi
    grep -Fq "injected mv failure: $target" "$test_root/fault.log"
    [[ $(shared_state) == "$state_before" ]]
    [[ ! -e $pam_backup && -f $originals/pam-greetd.absent ]]
    assert_rolled_back "$candidate_lua" "$test_root/old-pam"
    assert_no_scratch
done
test_project_override=""
run_isolated ./scripts/manage-greeter.sh activate --recovery-ready >/dev/null
assert_activated
[[ ! -e $pam_backup ]]
run_isolated ./scripts/manage-greeter.sh rollback >/dev/null
assert_rolled_back "$recovery_lua" "$recovery_pam"

# Also recognize a stale candidate backup, while preserving local edits.
cp -- "$test_root/old-pam" "$pam_backup"
run_isolated ./scripts/manage-greeter.sh rollback >"$test_root/rollback.log" 2>&1
assert_rolled_back "$recovery_lua" "$recovery_pam"
printf '# administrator change\n' >>"$pam_backup"
run_isolated ./scripts/manage-greeter.sh rollback >/dev/null
assert_rolled_back "$recovery_lua" "$pam_backup"
assert_no_scratch

echo "Isolated greeter stage/activate/rollback integration passed."
