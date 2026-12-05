#!/usr/bin/env bash
# shellcheck disable=SC2034

# Resolve the host directory exposed to the editor and the optional Python
# environment used only for static analysis. This file is sourced by launchers.

workbench_resolve_project_context() {
  local requested_dir="$1"
  local cursor parent fallback_root="" project_root=""
  local explicit_env="" env_candidate=""

  WORKBENCH_CONTEXT_ERROR=""
  WORKBENCH_LAUNCH_DIR="$(cd "${requested_dir}" && pwd -P)"

  # Prefer the nearest uv project/workspace carrying uv.lock. A member
  # pyproject.toml is retained as a fallback while walking toward the root.
  cursor="${WORKBENCH_LAUNCH_DIR}"
  while true; do
    if [[ -z "${fallback_root}" && -f "${cursor}/pyproject.toml" ]]; then
      fallback_root="${cursor}"
    fi
    if [[ -f "${cursor}/uv.lock" ]]; then
      project_root="${cursor}"
      break
    fi
    parent="$(dirname "${cursor}")"
    if [[ "${parent}" == "${cursor}" ]]; then
      break
    fi
    cursor="${parent}"
  done

  if [[ -z "${project_root}" ]]; then
    project_root="${fallback_root:-${WORKBENCH_LAUNCH_DIR}}"
  fi
  WORKBENCH_PROJECT_DIR="${project_root}"

  if [[ "${WORKBENCH_LAUNCH_DIR}" == "${WORKBENCH_PROJECT_DIR}" ]]; then
    WORKBENCH_CONTAINER_CWD="/workspace"
  else
    WORKBENCH_CONTAINER_CWD="/workspace/${WORKBENCH_LAUNCH_DIR#"${WORKBENCH_PROJECT_DIR}"/}"
  fi

  WORKBENCH_HOST_PYTHON_ENV=""
  WORKBENCH_PYTHON_ENV_SOURCE=""
  if [[ -n "${NVIM_WORKBENCH_PYTHON_ENV:-}" ]]; then
    explicit_env="${NVIM_WORKBENCH_PYTHON_ENV}"
    WORKBENCH_PYTHON_ENV_SOURCE="NVIM_WORKBENCH_PYTHON_ENV"
  elif [[ -n "${UV_PROJECT_ENVIRONMENT:-}" ]]; then
    explicit_env="${UV_PROJECT_ENVIRONMENT}"
    WORKBENCH_PYTHON_ENV_SOURCE="UV_PROJECT_ENVIRONMENT"
  fi

  if [[ -n "${explicit_env}" ]]; then
    if [[ "${explicit_env}" == /* ]]; then
      env_candidate="${explicit_env}"
    else
      env_candidate="${WORKBENCH_PROJECT_DIR}/${explicit_env}"
    fi
    if [[ ! -d "${env_candidate}" ]]; then
      WORKBENCH_CONTEXT_ERROR="${WORKBENCH_PYTHON_ENV_SOURCE} does not name an existing environment directory: ${env_candidate}"
      return 1
    fi
  else
    env_candidate="${WORKBENCH_PROJECT_DIR}/.venv"
    if [[ -L "${env_candidate}" && ! -d "${env_candidate}" ]]; then
      WORKBENCH_CONTEXT_ERROR="Python environment link is broken: ${env_candidate}"
      return 1
    fi
    if [[ ! -d "${env_candidate}" ]]; then
      return 0
    fi
    WORKBENCH_PYTHON_ENV_SOURCE="project .venv"
  fi

  WORKBENCH_HOST_PYTHON_ENV="$(cd "${env_candidate}" && pwd -P)"
}
