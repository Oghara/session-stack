#!/usr/bin/env bash
set -euo pipefail

if (( EUID != 0 )); then
    echo "Run this script as root." >&2
    exit 1
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source_dir="${script_dir}/../system/pam.d"
faillock_source="${script_dir}/../system/security/session-stack-faillock.conf"
faillock_target=/etc/security/session-stack-faillock.conf
tmpfiles_source="${script_dir}/../system/tmpfiles.d/session-stack.conf"
tmpfiles_target=/etc/tmpfiles.d/session-stack.conf
previous_password_sha=73923f10011569b66602e366d10bc8137ecd1932d9b738ccfd62247f92a66891
service_names=(
    session-stack-lock-password
    session-stack-lock-face
    session-stack-lock-fingerprint
)

install_service() {
    local service_name=$1
    local source_file="${source_dir}/${service_name}"
    local target_file="/etc/pam.d/${service_name}"

    install --owner=root --group=root --mode=0644 "$source_file" "$target_file"
    if command -v restorecon >/dev/null 2>&1; then
        restorecon "$target_file"
    fi
    echo "Installed $target_file"
}

validate_service_target() {
    local service_name=$1
    local source_file="${source_dir}/${service_name}"
    local target_file="/etc/pam.d/${service_name}"
    local current_sha

    [[ ! -e $target_file ]] && return
    cmp --silent "$source_file" "$target_file" && return

    if [[ $service_name == session-stack-lock-password ]]; then
        current_sha=$(sha256sum "$target_file" | awk '{print $1}')
        [[ $current_sha == "$previous_password_sha" ]] && return
    fi

    echo "Refusing to replace unexpected PAM service: $target_file" >&2
    return 1
}

validate_auxiliary_target() {
    local source_file=$1
    local target_file=$2

    if [[ -e $target_file ]] && ! cmp --silent "$source_file" "$target_file"; then
        echo "Refusing to replace unexpected lock-auth support file: $target_file" >&2
        return 1
    fi
}

# pam_faillock expects a user-owned, group-writable file. Keep the parent
# root-owned so the locker cannot replace another account's tally.
prepare_tally_rule() {
    account=$1
    if [[ ! $account =~ ^[a-zA-Z_][a-zA-Z0-9_.-]*$ ]] ||
            ! account_uid=$(id -u -- "$account") || [[ $account_uid == 0 ]]; then
        echo "Specify a non-root desktop username after apply." >&2
        return 1
    fi
    tally=/run/session-stack-faillock/$account
    rule=/etc/tmpfiles.d/session-stack-faillock-$account.conf
    rule_text="f $tally 0660 $account root - -"
    if [[ -L $rule || ( -e $rule && ! -f $rule ) ]] ||
            { [[ -f $rule ]] && ! cmp --silent "$rule" - <<<"$rule_text"; }; then
        echo "Refusing to overwrite unexpected tally rule: $rule" >&2
        return 1
    fi
}

tally_directory_safe() {
    [[ -d /run/session-stack-faillock && ! -L /run/session-stack-faillock &&
        $(stat -c '%u:%g:%a' /run/session-stack-faillock) == 0:0:755 ]]
}

tally_safe() {
    [[ -f $tally && ! -L $tally &&
        $(stat -c '%u:%g:%a' "$tally") == "$account_uid:0:660" ]]
}

install_auxiliary_files() {
    if [[ -e /run/session-stack-faillock || -L /run/session-stack-faillock ]] &&
            ! tally_directory_safe; then
        echo "Unsafe lock faillock directory owner or mode." >&2
        return 1
    fi
    install --owner=root --group=root --mode=0644 "$faillock_source" "$faillock_target"
    install --owner=root --group=root --mode=0644 "$tmpfiles_source" "$tmpfiles_target"
    install --owner=root --group=root --mode=0644 /dev/stdin "$rule" <<<"$rule_text"
    systemd-tmpfiles --create "$tmpfiles_target"
    if ! tally_directory_safe; then
        echo "Could not provision a safe lock faillock directory." >&2
        return 1
    fi
    # Type f preserves a live lockout when reinstalling the service.
    systemd-tmpfiles --create "$rule"
    if ! tally_safe; then
        echo "Could not provision a private lock tally for $account." >&2
        return 1
    fi
}

# Hyprlock delegates to this service, so removing it would break lock recovery.
hyprlock_depends_on_password_service() {
    local hyprlock_file=${1:-/etc/pam.d/hyprlock}

    [[ -e $hyprlock_file ]] || return 1
    grep -Eq '^[[:space:]]*auth[[:space:]]+(include|substack)[[:space:]]+session-stack-lock-password([[:space:]]|$)' \
        "$hyprlock_file"
}

remove_service() {
    local service_name=$1
    local source_file="${source_dir}/${service_name}"
    local target_file="/etc/pam.d/${service_name}"

    if [[ ! -e $target_file ]]; then
        echo "Already absent: $target_file"
        return
    fi

    if ! cmp --silent "$source_file" "$target_file"; then
        echo "Refusing to remove modified PAM service: $target_file" >&2
        return 1
    fi

    unlink -- "$target_file"
    echo "Removed $target_file"
}

file_status() {
    if [[ ! -e $2 ]]; then
        echo "missing: $2"
    elif cmp --silent "$1" "$2"; then
        echo "current: $2"
    else
        echo "different: $2"
    fi
}

show_status() {
    local service_name
    for service_name in "${service_names[@]}"; do
        file_status "$source_dir/$service_name" "/etc/pam.d/$service_name"
    done
    file_status "$faillock_source" "$faillock_target"
    file_status "$tmpfiles_source" "$tmpfiles_target"

    local file user found_tally=0
    for file in /etc/tmpfiles.d/session-stack-faillock-*.conf; do
        [[ -e $file || -L $file ]] || continue
        found_tally=1
        user=${file##*/session-stack-faillock-}
        if prepare_tally_rule "${user%.conf}" 2>/dev/null && tally_directory_safe && tally_safe; then
            echo "current: $rule and $tally"
        else
            echo "missing or unsafe tally or rule: $file"
        fi
    done
    (( found_tally )) || echo "No per-account tally rules installed."
}

validate_targets() {
    local service_name

    for service_name in "${service_names[@]}"; do
        validate_service_target "$service_name"
    done
}

case "${1:-apply}" in
    apply)
        prepare_tally_rule "${2:-${SUDO_USER:-}}"
        validate_targets
        validate_auxiliary_target "$faillock_source" "$faillock_target"
        validate_auxiliary_target "$tmpfiles_source" "$tmpfiles_target"
        install_auxiliary_files
        for service_name in "${service_names[@]}"; do
            install_service "$service_name"
        done
        ;;
    remove)
        validate_targets
        if hyprlock_depends_on_password_service; then
            echo "Refusing to remove: /etc/pam.d/hyprlock still includes session-stack-lock-password." >&2
            echo "Restore your previous Hyprlock PAM configuration before removing these services." >&2
            exit 1
        fi
        for service_name in "${service_names[@]}"; do
            remove_service "$service_name"
        done
        # Leave active counts in /run until reboot. Keep locally edited rules.
        for file in /etc/tmpfiles.d/session-stack-faillock-*.conf; do
            [[ -f $file && ! -L $file ]] || continue
            user=${file##*/session-stack-faillock-}
            if prepare_tally_rule "${user%.conf}"; then
                rm -- "$file"
            fi
        done
        ;;
    status)
        show_status
        ;;
    *)
        echo "Usage: $0 [apply [USER]|remove|status]" >&2
        exit 2
        ;;
esac
