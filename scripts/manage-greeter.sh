#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
project_root=$(cd -- "$script_dir/.." && pwd)
source_config="$project_root/quickshell/session-stack-greeter"
install_base=/usr/local/share/session-stack-greeter
release_base="$install_base/releases"
current_link="$install_base/current"
launcher_dir=/usr/local/lib/session-stack-greeter
launcher_target="$launcher_dir/launch-greeter"
biometric_helper_target="$launcher_dir/authenticate-biometric"
pam_module_target="$launcher_dir/pam_session_stack_greeter.so"
pam_module_manifest_target="$launcher_dir/pam_session_stack_greeter.manifest"
greetd_target=/etc/greetd/hyprland.lua
greetd_backup=/etc/greetd/hyprland.lua.pre-session-stack-greeter
greetd_config_target=/etc/greetd/config.toml
greetd_config_source="$project_root/system/greetd/config.toml"
greetd_config_backup=/etc/greetd/config.toml.pre-session-stack-greeter
candidate_lua="$project_root/system/greetd/hyprland-session-stack.lua"
recovery_lua="$project_root/system/greetd/hyprland-regreet.lua"
pam_target=/etc/pam.d/greetd
pam_storage=/etc/session-stack-greeter
pam_backup="$pam_storage/greetd.pam.original"
legacy_pam_backup=/etc/pam.d/greetd.pre-session-stack-greeter
candidate_pam="$project_root/system/pam.d/greetd-session-stack"
recovery_pam="$project_root/system/pam.d/greetd-recovery"
# Absence markers live outside /etc/pam.d, where any file is a PAM service.
originals_dir="$install_base/originals"
greetd_absent_marker="$originals_dir/greetd-hyprland.lua.absent"
pam_absent_marker="$originals_dir/pam-greetd.absent"
lock_file="$launcher_dir/.manage.lock"

# --- Locking, release materialization and PAM scratch storage ---

require_root() {
    if (( EUID != 0 )); then
        echo "Run this command with sudo." >&2
        exit 1
    fi
}

tree_digest() {
    local tree=$1
    find "$tree" -type f -printf '%P\0' | sort -z \
        | while IFS= read -r -d '' relative_path; do
            printf '%s  %s\n' \
                "$(sha256sum "$tree/$relative_path" | awk '{print $1}')" \
                "$relative_path"
        done | sha256sum | awk '{print $1}'
}

materialize_release() {
    local target=$1
    cp -a -- "$source_config/." "$target/"
    unlink -- "$target/common"
    cp -a -- "$project_root/quickshell/common" "$target/common"
    "$project_root/scripts/generate-system-data.py" \
        --write-policy --output "$target/GeneratedSystemData.qml"
}

release_tree_is_immutable() {
    local tree=$1
    [[ -z $(find "$tree" \( ! -user root -o ! -group root -o ! -type d ! -type f \
        -o -type d ! -perm 0555 -o -type f ! -perm 0444 \) -print -quit) ]]
}

# Serialize every mutating command, including the compatibility check.
acquire_lock() {
    install -d -o root -g root -m 0755 "$launcher_dir"
    exec {manage_lock_fd}>"$lock_file"
    if ! flock -n "$manage_lock_fd"; then
        echo "Another manage-greeter.sh operation is running." >&2
        exit 1
    fi
    # Scratch left by an interrupted run is never part of a live release.
    local stale
    for stale in "$release_base"/.stage.* "$launcher_dir"/.stage-work.*; do
        if [[ -d $stale && ! -L $stale ]]; then
            chmod -R u+w -- "$stale" 2>/dev/null || true
            rm -rf -- "$stale"
        fi
    done
    # A journal left behind holds snapshots from a failed restore; keep it.
    for stale in "$launcher_dir"/.txn.*; do
        if [[ -d $stale ]]; then
            echo "Warning: unrestored snapshots remain in $stale." >&2
        fi
    done
}

# Run under the manager lock, only for activate and rollback. Keep the original
# and all scratch files out of the PAM service namespace, even on SIGKILL.
prepare_pam_storage() {
    local path
    if [[ -L $pam_storage ]]; then
        echo "Refusing symlinked PAM storage: $pam_storage" >&2
        return 1
    fi
    install -d -o root -g root -m 0700 "$pam_storage"
    for path in "$pam_storage"/.work.??????; do
        if [[ -f $path && ! -L $path ]]; then
            rm -f -- "$path"
        fi
    done
    for path in "$pam_backup" "$legacy_pam_backup"; do
        if [[ -L $path || ( -e $path && ! -f $path ) ]]; then
            echo "Refusing non-regular PAM backup: $path" >&2
            return 1
        fi
    done
    if [[ -f $legacy_pam_backup ]]; then
        if [[ -f $pam_backup ]]; then
            if ! cmp --silent -- "$legacy_pam_backup" "$pam_backup"; then
                echo "Conflicting PAM originals. Preserving both backups." >&2
                return 1
            fi
            unlink -- "$legacy_pam_backup"
        else
            mv --no-copy -T -- "$legacy_pam_backup" "$pam_backup"
        fi
    fi
}

config_temp() {
    local target=$1
    if [[ $target == "$pam_target" || $target == "$pam_backup" ]]; then
        mktemp --tmpdir="$pam_storage" .work.XXXXXX
    else
        mktemp --tmpdir="$(dirname -- "$target")" ".$(basename -- "$target").XXXXXX"
    fi
}

# --- Transactional file replacement ---

# Replacement journal. Each replaced file is snapshotted before the rename so a
# failure before commit can put every touched path back as it was.
txn_dir=""
txn_targets=()
txn_snapshots=()
txn_link_target=""
txn_link_switched=0
txn_created_release=""

txn_begin() {
    txn_dir=$(mktemp -d --tmpdir="$launcher_dir" .txn.XXXXXX)
    chmod 0700 "$txn_dir"
    txn_targets=()
    txn_snapshots=()
    txn_link_target=""
    txn_link_switched=0
    txn_created_release=""
}

# Atomically place a prepared file (already owned and moded) at its target.
txn_place() {
    local prepared=$1
    local target=$2
    local snapshot=""
    if [[ -L $target || ( -e $target && ! -f $target ) ]]; then
        echo "Refusing to replace non-regular path: $target" >&2
        return 1
    fi
    if [[ -f $target ]]; then
        snapshot="$txn_dir/${#txn_targets[@]}"
        # txn_install calls this function in a conditional, which suppresses
        # errexit. Never replace a file without a usable rollback copy.
        if ! cp -a -- "$target" "$snapshot" || ! cmp --silent -- "$target" "$snapshot"; then
            echo "Could not snapshot $target. Leaving it unchanged." >&2
            return 1
        fi
    fi
    # rename(2) is atomic: a failed swap leaves the target untouched, so only
    # a completed swap enters the journal.
    if ! mv --no-copy -fT -- "$prepared" "$target"; then
        [[ -z $snapshot ]] || rm -f -- "$snapshot"
        return 1
    fi
    txn_targets+=("$target")
    txn_snapshots+=("$snapshot")
}

# Require an atomic rename even if /etc/pam.d is a separate mount.
txn_install() {
    local source=$1
    local target=$2
    local mode=${3:-0644}
    local prepared
    prepared=$(config_temp "$target")
    if ! install -o root -g root -m "$mode" -- "$source" "$prepared" \
            || ! cmp --silent -- "$source" "$prepared"; then
        rm -f -- "$prepared"
        echo "Could not prepare $target." >&2
        return 1
    fi
    if ! txn_place "$prepared" "$target"; then
        rm -f -- "$prepared"
        return 1
    fi
}

txn_abort() {
    local index
    local target
    local snapshot
    local restore
    local failed=0
    if [[ -z $txn_dir ]]; then
        return 0
    fi
    set +e
    if (( txn_link_switched )); then
        if [[ -n $txn_link_target ]]; then
            ln -sfn -- "$txn_link_target" "$current_link.restore.$$" \
                && mv -Tf -- "$current_link.restore.$$" "$current_link" \
                || failed=1
        else
            rm -f -- "$current_link" || failed=1
        fi
    fi
    for (( index = ${#txn_targets[@]} - 1; index >= 0; index-- )); do
        target=${txn_targets[index]}
        snapshot=${txn_snapshots[index]}
        if [[ -z $snapshot ]]; then
            rm -f -- "$target" || failed=1
            continue
        fi
        if ! restore=$(config_temp "$target") \
                || ! cp -a -- "$snapshot" "$restore" \
                || ! mv --no-copy -fT -- "$restore" "$target"; then
            failed=1
            rm -f -- "${restore:-}"
        fi
    done
    if [[ -n $txn_created_release && -d $txn_created_release ]]; then
        chmod -R u+w -- "$txn_created_release"
        rm -rf -- "$txn_created_release"
    fi
    if (( failed )); then
        echo "Restoring the previous state failed; snapshots kept in $txn_dir." >&2
    else
        rm -rf -- "$txn_dir"
        echo "Restored the previous state." >&2
    fi
    txn_dir=""
    set -e
}

txn_commit() {
    rm -rf -- "$txn_dir"
    txn_dir=""
    txn_targets=()
    txn_snapshots=()
    txn_created_release=""
    txn_link_switched=0
}

is_shared_object() {
    [[ -s $1 && $(head -c 4 -- "$1" | od -An -tx1 | tr -d ' \n') == 7f454c46 ]]
}

# Build every artifact into scratch space and validate it before any live path
# changes; then swap the shared launcher, helper, module and manifest, and move
# the release pointer last. Any failure restores the previous files.
# Scratch paths are globals: an EXIT trap runs after function locals are gone.
stage_dir=""
work_dir=""
next_link=""

# --- Release staging and status ---

deploy_release() {
    local mode=$1
    local upgrade_selector=0
    local digest
    local release_name
    local release_dir
    local pam_source="$project_root/src/pam_session_stack_greeter.c"

    cleanup_stage() {
        txn_abort
        if [[ -n ${stage_dir:-} && -d $stage_dir \
                && $stage_dir == "$release_base"/.stage.* ]]; then
            chmod -R u+w -- "$stage_dir"
            rm -rf -- "$stage_dir"
        fi
        if [[ -n ${work_dir:-} && -d $work_dir \
                && $work_dir == "$launcher_dir"/.stage-work.* ]]; then
            rm -rf -- "$work_dir"
        fi
        rm -f -- "${next_link:-}"
    }

    require_root
    acquire_lock
    if grep -Fq 'pam_session_stack_greeter.so' "$pam_target" 2>/dev/null &&
            ! cmp --silent "$candidate_pam" "$pam_target"; then
        if [[ $mode == stage ]]; then
            echo "The active selector needs the new PAM controls. Review the policy and use attended activation." >&2
            exit 1
        fi
        upgrade_selector=1
    fi
    install -d -o root -g root -m 0755 "$release_base" "$launcher_dir"
    trap cleanup_stage EXIT

    # Prepare: nothing live is touched in this phase.
    stage_dir=$(mktemp -d --tmpdir="$release_base" .stage.XXXXXX)
    materialize_release "$stage_dir"
    digest=$(tree_digest "$stage_dir")
    release_name=${digest:0:20}
    release_dir="$release_base/$release_name"
    chown -R root:root "$stage_dir"
    find "$stage_dir" -type d -exec chmod 0755 {} +
    find "$stage_dir" -type f -exec chmod 0644 {} +
    chmod -R a-w "$stage_dir"
    if [[ ! -r $stage_dir/shell.qml ]] \
            || [[ $(tree_digest "$stage_dir") != "$digest" ]]; then
        echo "Staged greeter release failed validation." >&2
        exit 1
    fi

    work_dir=$(mktemp -d --tmpdir="$launcher_dir" .stage-work.XXXXXX)
    chmod 0700 "$work_dir"
    install -o root -g root -m 0755 \
        "$project_root/scripts/launch-greeter.sh" "$work_dir/launch-greeter"
    install -o root -g root -m 0755 \
        "$project_root/scripts/authenticate-greeter-biometric.sh" \
        "$work_dir/authenticate-biometric"
    TMPDIR="$work_dir" cc -std=c17 -O2 -fPIC -shared \
        -Wall -Wextra -Werror \
        -Wl,-z,relro,-z,now \
        "$pam_source" -lpam \
        -o "$work_dir/pam-module"
    chown root:root "$work_dir/pam-module"
    chmod 0644 "$work_dir/pam-module"
    printf '%s %s\n' \
        "$(sha256sum "$pam_source" | awk '{print $1}')" \
        "$(sha256sum "$work_dir/pam-module" | awk '{print $1}')" \
        > "$work_dir/pam-manifest"
    chown root:root "$work_dir/pam-manifest"
    chmod 0644 "$work_dir/pam-manifest"
    if ! cmp --silent "$project_root/scripts/launch-greeter.sh" \
                "$work_dir/launch-greeter" \
            || ! cmp --silent "$project_root/scripts/authenticate-greeter-biometric.sh" \
                "$work_dir/authenticate-biometric" \
            || ! is_shared_object "$work_dir/pam-module" \
            || ! bash -n "$work_dir/launch-greeter"; then
        echo "Staged greeter launcher or PAM module failed validation." >&2
        exit 1
    fi
    next_link="$install_base/.current.$$"
    rm -f -- "$next_link"
    ln -s "releases/$release_name" "$next_link"

    # Activation and staging share a journal. On upgrades tighten the controls
    # before replacing the selector, so a denial cannot fall through to password.
    if [[ $mode == activate ]]; then
        prepare_activation
    fi
    txn_begin
    if (( upgrade_selector )); then
        txn_install "$candidate_pam" "$pam_target"
    fi
    if [[ ! -e $release_dir && ! -L $release_dir ]]; then
        mv -T -- "$stage_dir" "$release_dir"
        stage_dir=""
        txn_created_release=$release_dir
    elif [[ -d $release_dir && ! -L $release_dir ]]; then
        # A damaged copy of this content-addressed release is repaired in place.
        if [[ $(tree_digest "$release_dir") != "$digest" ]] \
                || ! release_tree_is_immutable "$release_dir"; then
            mv --exchange --no-copy -T -- "$stage_dir" "$release_dir"
        fi
    else
        echo "Refusing to replace unsafe release path: $release_dir" >&2
        exit 1
    fi
    txn_place "$work_dir/launch-greeter" "$launcher_target"
    txn_place "$work_dir/authenticate-biometric" "$biometric_helper_target"
    txn_place "$work_dir/pam-module" "$pam_module_target"
    txn_place "$work_dir/pam-manifest" "$pam_module_manifest_target"
    if [[ -L $current_link ]]; then
        txn_link_target=$(readlink -- "$current_link")
    elif [[ -e $current_link ]]; then
        echo "Refusing to replace non-symlink release pointer: $current_link" >&2
        exit 1
    fi
    mv -Tf -- "$next_link" "$current_link"
    txn_link_switched=1
    if [[ $(readlink -- "$current_link") != "releases/$release_name" \
            || ! -r $current_link/shell.qml || ! -r $current_link/auth-policy ]]; then
        echo "Release pointer failed validation." >&2
        exit 1
    fi
    if [[ $mode == activate ]]; then
        install_activation "$upgrade_selector"
    fi
    txn_commit
    cleanup_stage
    trap - EXIT
    echo "Staged greeter release $release_name."
}

status() {
    local result=0
    local expected_dir
    local expected_digest
    local expected_release_name
    local expected_link_target
    local current_release
    local status_tmp_base=${TMPDIR:-/tmp}

    if [[ ! -d $status_tmp_base || ! -w $status_tmp_base ]]; then
        status_tmp_base=$release_base
    fi
    expected_dir=$(mktemp -d --tmpdir="$status_tmp_base" .status.XXXXXX)
    cleanup_status() {
        if [[ -n ${expected_dir:-} && -d $expected_dir ]]; then
            rm -rf -- "$expected_dir"
        fi
    }
    trap cleanup_status EXIT
    materialize_release "$expected_dir"
    expected_digest=$(tree_digest "$expected_dir")
    expected_release_name=${expected_digest:0:20}
    expected_link_target="releases/$expected_release_name"
    current_release=$(readlink -f -- "$current_link" 2>/dev/null || true)

    if [[ -L $current_link && -r $current_link/shell.qml ]]; then
        echo "staged: $(readlink -f -- "$current_link")"
    else
        echo "staged: unavailable"
        result=1
    fi

    if [[ -L $current_link ]] \
            && [[ $(readlink -- "$current_link") == "$expected_link_target" ]] \
            && [[ -d $current_release ]] \
            && [[ $(tree_digest "$current_release") == "$expected_digest" ]] \
            && release_tree_is_immutable "$current_release"; then
        echo "QML release: current"
    else
        echo "QML release: missing or stale"
        result=1
    fi

    if [[ -f $launcher_target ]] \
            && cmp --silent "$project_root/scripts/launch-greeter.sh" "$launcher_target"; then
        echo "launcher: current"
    else
        echo "launcher: missing or stale"
        result=1
    fi

    if [[ -f $biometric_helper_target ]] \
            && cmp --silent "$project_root/scripts/authenticate-greeter-biometric.sh" \
                "$biometric_helper_target"; then
        echo "biometric helper: current"
    else
        echo "biometric helper: missing or stale"
        result=1
    fi

    local recorded_source_digest=""
    local recorded_module_digest=""
    if [[ -r $pam_module_manifest_target ]]; then
        read -r recorded_source_digest recorded_module_digest \
            < "$pam_module_manifest_target" || true
    fi
    if [[ -f $pam_module_target ]] \
            && [[ $(stat -c '%U:%G:%a' "$pam_module_target") == root:root:644 ]] \
            && [[ $recorded_source_digest == \
                "$(sha256sum "$project_root/src/pam_session_stack_greeter.c" \
                    | awk '{print $1}')" ]] \
            && [[ $recorded_module_digest == \
                "$(sha256sum "$pam_module_target" | awk '{print $1}')" ]]; then
        echo "PAM selector module: current"
    else
        echo "PAM selector module: missing or unsafe"
        result=1
    fi

    if cmp --silent "$candidate_lua" "$greetd_target"; then
        echo "greetd: Session Stack Greeter selected for next greeter start"
    elif cmp --silent "$recovery_lua" "$greetd_target"; then
        echo "greetd: ReGreet recovery selected"
    else
        echo "greetd: externally managed configuration"
    fi

    if cmp --silent "$candidate_pam" "$pam_target"; then
        echo "PAM: Session Stack biometric selection enabled"
    elif cmp --silent "$recovery_pam" "$pam_target"; then
        echo "PAM: standard password recovery policy selected"
    else
        echo "PAM: externally managed configuration"
    fi
    cleanup_status
    trap - EXIT
    return "$result"
}

# --- Activation and rollback ---

is_packaged_candidate() {
    local candidate=$1 path=$2
    if cmp --silent "$candidate" "$path"; then
        return 0
    fi
    # Exact digest of the pre-policy selector shipped through eef6d7e.
    # Preserve administrator variants even if they also reference the module.
    [[ $candidate == "$candidate_pam" &&
        $(sha256sum <"$path") == "b4acf3c87cf2747cea07e1f171755580851a9bc348503c55bec5680a4a84818e  -" ]]
}

# Record what /etc held before the first activation. A backup holds the
# original file; an absence marker records that there was none. Either record
# survives later activate/rollback cycles, so a re-activation never mistakes
# the candidate (or the recovery fallback) for the original.
record_original() {
    local target=$1
    local backup=$2
    local candidate=$3
    local recovery=$4
    local marker=$5
    if [[ -f $backup ]]; then
        return 0
    fi
    if [[ -e $marker ]]; then
        # A file that appeared later and is ours is not an admin original.
        if [[ ! -f $target ]] || is_packaged_candidate "$candidate" "$target" \
                || cmp --silent "$recovery" "$target"; then
            return 0
        fi
    elif [[ -f $target ]] && is_packaged_candidate "$candidate" "$target"; then
        echo "Not recording $target as the original: it is already the candidate." >&2
        return 0
    fi
    if [[ -f $target ]]; then
        local prepared
        prepared=$(config_temp "$backup")
        install -o root -g root -m 0644 -- "$target" "$prepared"
        mv --no-copy -fT -- "$prepared" "$backup"
        rm -f -- "$marker"
    else
        install -d -o root -g root -m 0755 "$originals_dir"
        install -o root -g root -m 0644 /dev/null "$marker"
    fi
}

# The file rollback writes back: the recorded original unless it is missing or
# is the candidate itself (left by older versions of this script).
rollback_source() {
    local backup=$1
    local candidate=$2
    local recovery=$3
    if [[ -f $backup ]] && ! is_packaged_candidate "$candidate" "$backup"; then
        printf '%s\n' "$backup"
        return
    fi
    if [[ -f $backup ]]; then
        echo "Ignoring $backup: it holds the Session Stack candidate." >&2
    fi
    printf '%s\n' "$recovery"
}

activate() {
    require_root
    if [[ ${1:-} != --recovery-ready ]]; then
        echo "Refusing activation without --recovery-ready." >&2
        echo "First verify a TTY login and keep a root shell available." >&2
        exit 2
    fi
    deploy_release activate
    echo "Session Stack Greeter will be used on the next greetd start."
    echo "greetd was not restarted. Roll back with: sudo $0 rollback"
}

prepare_activation() {
    prepare_pam_storage
    install -d -o root -g root -m 0755 /etc/greetd
    record_original "$greetd_target" "$greetd_backup" \
        "$candidate_lua" "$recovery_lua" "$greetd_absent_marker"
    record_original "$pam_target" "$pam_backup" \
        "$candidate_pam" "$recovery_pam" "$pam_absent_marker"
}

install_activation() {
    local upgraded_selector=$1
    if [[ ! -r $current_link/shell.qml || ! -x $launcher_target \
            || ! -f $pam_module_target ]]; then
        echo "Staged greeter release is incomplete; not activating." >&2
        exit 1
    fi
    if [[ ! -e $greetd_config_target ]]; then
        txn_install "$greetd_config_source" "$greetd_config_target"
    elif ! grep -Fq '/etc/greetd/hyprland.lua' "$greetd_config_target"; then
        if [[ ! -e $greetd_config_backup ]]; then
            install -o root -g root -m 0644 "$greetd_config_target" "$greetd_config_backup"
        fi
        txn_install "$greetd_config_source" "$greetd_config_target"
    fi
    # PAM before the compositor config: the candidate greeter must never run
    # against a PAM stack without the selector module.
    if (( ! upgraded_selector )); then
        txn_install "$candidate_pam" "$pam_target"
    fi
    txn_install "$candidate_lua" "$greetd_target"
}

rollback() {
    local lua_source
    local pam_source
    require_root
    acquire_lock
    prepare_pam_storage
    lua_source=$(rollback_source "$greetd_backup" "$candidate_lua" "$recovery_lua")
    pam_source=$(rollback_source "$pam_backup" "$candidate_pam" "$recovery_pam")

    trap txn_abort EXIT
    txn_begin
    if [[ -f $greetd_config_backup ]]; then
        txn_install "$greetd_config_backup" "$greetd_config_target"
    fi
    # Compositor config before PAM, the reverse of activation.
    txn_install "$lua_source" "$greetd_target"
    txn_install "$pam_source" "$pam_target"
    txn_commit
    trap - EXIT
    if [[ -f $greetd_config_backup ]]; then
        echo "Restored the pre-Session-Stack greetd configuration."
    fi
    if [[ $lua_source == "$greetd_backup" ]]; then
        echo "Restored the original Hyprland greeter configuration."
    else
        echo "Selected the packaged ReGreet recovery configuration."
    fi
    if [[ $pam_source == "$pam_backup" ]]; then
        echo "Restored the pre-Session-Stack greetd PAM policy."
    else
        echo "Selected the packaged recovery PAM policy."
    fi
    echo "greetd was not restarted; the change applies at its next start."
}

case "${1:-}" in
    stage)
        deploy_release stage
        ;;
    status)
        status
        ;;
    activate)
        activate "${2:-}"
        ;;
    rollback)
        rollback
        ;;
    *)
        echo "Usage: $0 stage|status|activate --recovery-ready|rollback" >&2
        exit 2
        ;;
esac
