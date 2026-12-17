#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
project_root=$(cd -- "$script_dir/../.." && pwd)
helper="$project_root/scripts/authenticate-greeter-biometric.sh"

# Only PAM, as root, may run a scan. Account and selector checks run as
# namespace root in test-deployment.sh.
if (( EUID != 0 )) && "$helper" 'session-stack-greeter:fingerprint:v1' "$(id -un)"; then
    echo "Biometric helper ran for an unprivileged caller." >&2
    exit 1
fi

echo "Biometric selector helper fail-closed checks passed."
