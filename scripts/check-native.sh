#!/usr/bin/env bash
set -euo pipefail
project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# The distro's unversioned qmllint can still point to Qt 5.
qt_bin=/usr/lib/qt6/bin
# The lock-only package omits the greeter.
shopt -s nullglob
"$qt_bin/qmllint" --max-warnings 0 "$project_dir"/quickshell/{common,session-stack-lock,session-stack-greeter}/*.{qml,js}
bash -n "$project_dir/session-stack"
bash -n "$project_dir/scripts/session-stack-lock"
for source in "$project_dir"/scripts/*.sh; do bash -n "$source"; done
QT_QPA_PLATFORM=offscreen "$qt_bin/qmltestrunner" -input "$project_dir/tests/qml" -o -,txt
