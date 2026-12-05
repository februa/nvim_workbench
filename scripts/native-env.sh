#!/usr/bin/env bash
# shellcheck disable=SC2034
# Sourced by setup and launch; keep host configuration and state separate.
workbench_native_env() {
  local root="${NVIM_WORKBENCH_NATIVE_ROOT:-${HOME}/.local/share/nvim-workbench/native}"
  local generation="${1:-${root}/current}"
  if [[ -d "${generation}" ]]; then
    generation="$(cd "${generation}" && pwd -P)"
  fi
  export XDG_CONFIG_HOME="${generation}/config"
  export XDG_DATA_HOME="${generation}/data"
  export XDG_CACHE_HOME="${root}/cache"
  export XDG_STATE_HOME="${root}/state"
  export DENO_DIR="${generation}/deno"
  export NVIM_APPNAME=nvim
  unset NVIM_CONTAINER
  local brew_prefix
  brew_prefix="$(brew --prefix)"
  export PATH="${brew_prefix}/bin:${brew_prefix}/opt/llvm/bin:${PATH}"
  WORKBENCH_NATIVE_NVIM="${NVIM_WORKBENCH_NATIVE_BIN:-${brew_prefix}/bin/nvim}"
}
