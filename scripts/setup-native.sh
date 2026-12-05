#!/usr/bin/env bash
set -euo pipefail
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${repo_dir}/scripts/native-env.sh"
root="${NVIM_WORKBENCH_NATIVE_ROOT:-${HOME}/.local/share/nvim-workbench/native}"
generation="${root}/generations/$(date +%Y%m%d-%H%M%S)-$$"
workbench_native_env "${generation}"
for tool in "${WORKBENCH_NATIVE_NVIM}" deno tree-sitter lua-language-server pyright-langserver ruff stylua rg fd clangd cc; do
  command -v "${tool}" >/dev/null || { echo "Missing native dependency: ${tool}" >&2; exit 1; }
done
mkdir -p "${XDG_CONFIG_HOME}" "${XDG_DATA_HOME}/nvim" "${XDG_STATE_HOME}" "${XDG_CACHE_HOME}"
cp -R "${repo_dir}/config/nvim" "${XDG_CONFIG_HOME}/nvim"
"${repo_dir}/scripts/clone-dpp-core" "${repo_dir}/config/nvim/dpp/core.tsv" "${XDG_DATA_HOME}/nvim/dpp"
export WORKBENCH_REPO_DIR="${repo_dir}"
for phase in state install state; do
  DPP_BUILD_PHASE="${phase}" "${WORKBENCH_NATIVE_NVIM}" --headless -u NONE '+lua dofile(vim.env.WORKBENCH_REPO_DIR .. "/tests/build-dpp.lua")'
done
for mode in 0 1; do
  NVIM_NERD_FONT="${mode}" "${WORKBENCH_NATIVE_NVIM}" --headless '+lua dofile(vim.env.WORKBENCH_REPO_DIR .. "/tests/warm-denops.lua")'
done
"${WORKBENCH_NATIVE_NVIM}" --headless '+lua dofile(vim.env.WORKBENCH_REPO_DIR .. "/tests/install-parsers.lua")'
for mode in 0 1; do
  NVIM_NERD_FONT="${mode}" "${WORKBENCH_NATIVE_NVIM}" --headless '+lua dofile(vim.env.WORKBENCH_REPO_DIR .. "/tests/smoke.lua")'
done
# Record the native tool versions and exact plugin commits for this generation.
{
  brew list --versions
  "${WORKBENCH_NATIVE_NVIM}" --version
  deno --version
  for plugin in "${XDG_DATA_HOME}"/nvim/dpp/repos/github.com/*/*; do
    printf '%s %s\n' "${plugin}" "$(git -C "${plugin}" rev-parse HEAD)"
  done
} > "${generation}/manifest.txt"
touch "${XDG_CONFIG_HOME}/nvim/.ready"
# Generated dpp state contains absolute paths: retain generation paths unchanged.
ln -s "${generation}" "${root}/current.next.$$"
python3 - "${root}/current.next.$$" "${root}/current" <<'PYTHON'
import os, sys
os.replace(sys.argv[1], sys.argv[2])
PYTHON
echo "Native workbench ready: ${generation}"
