#!/usr/bin/env bash
set -euo pipefail

project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
# The installer and the screen locker must run as different UIDs. Give
# them disposable accounts, PAM services, tmpfiles rules and runtime files.
if ! unshare --map-auto --map-root-user -- true 2>/dev/null; then
    echo "Skipping lock tally integration: subordinate UID/GID mappings unavailable." >&2
    exit 0
fi
unshare --map-auto --map-root-user -- bwrap \
    --ro-bind /usr /usr --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib /lib64 \
    --tmpfs /tmp --tmpfs /run --tmpfs /etc --proc /proc --dev /dev \
    --ro-bind "$project" /src --chdir /src -- bash -eu <<'TEST'
mkdir /etc/{pam.d,tmpfiles.d,security}
printf 'root:x:0:0:root:/root:/bin/bash\noperator:x:1000:1000:Operator:/home/operator:/bin/bash\n' >/etc/passwd
printf 'root:x:0:\noperator:x:1000:\n' >/etc/group
tally=/run/session-stack-faillock/operator
./scripts/manage-quickshell-lock-pam.sh apply operator >/dev/null
[[ $(stat -c '%u:%g:%a' "$tally") == 1000:0:660 ]]
cc -std=c17 -Wall -Wextra -Werror tests/pam-tally.c -lpam -o /tmp/check
# Exercise the installed limit without requesting or checking any password.
config=/etc/security/session-stack-faillock.conf
for action in preauth authfail authsucc; do
    printf 'auth required pam_faillock.so %s nodelay conf=%s\n' \
        "$action" "$config" >"/etc/pam.d/$action"
done
expect() {
    local result=0
    setpriv --reuid=1000 --regid=1000 --clear-groups /tmp/check /etc/pam.d "$1" || result=$?
    [[ $result == "$2" ]] || { echo "$1 returned $result, expected $2" >&2; exit 1; }
}
expect preauth 0
expect authfail 3
expect authsucc 0
expect authfail 3
expect authfail 3
expect preauth 0
expect authfail 3
./scripts/manage-quickshell-lock-pam.sh apply operator >/dev/null
expect preauth 1
sed -i 's/^unlock_time=600$/unlock_time=1/' "$config"
sleep 2
expect preauth 0

# A new boot must recreate the file without invoking the installer.
rm "$tally"
rmdir /run/session-stack-faillock
LC_ALL=C systemd-tmpfiles --create /etc/tmpfiles.d/session-stack*.conf
[[ $(stat -c '%u:%g:%a' /run/session-stack-faillock) == 0:0:755 ]]
[[ $(stat -c '%u:%g:%a' "$tally") == 1000:0:660 ]]
expect preauth 0
./scripts/manage-quickshell-lock-pam.sh status | grep -F "and $tally"
chmod 0777 /run/session-stack-faillock
if ./scripts/manage-quickshell-lock-pam.sh apply operator >/dev/null 2>&1; then
    echo "Accepted an unsafe tally directory." >&2
    exit 1
fi
chmod 0755 /run/session-stack-faillock
./scripts/manage-quickshell-lock-pam.sh remove >/dev/null
[[ ! -e /etc/tmpfiles.d/session-stack-faillock-operator.conf && -f $tally ]]
./scripts/manage-quickshell-lock-pam.sh status | grep -Fx "No per-account tally rules installed."
echo "Isolated password tally, reset, expiry and boot recreation passed."
TEST
