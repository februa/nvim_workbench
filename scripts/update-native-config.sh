#!/usr/bin/env bash
# Apply everyday configuration edits without rebuilding plugins or parsers.
set -euo pipefail
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${repo_dir}/scripts/native-env.sh"
workbench_native_env
export WORKBENCH_NATIVE_NVIM
python3 "${repo_dir}/scripts/update-native-config.py" "${repo_dir}/config/nvim"
