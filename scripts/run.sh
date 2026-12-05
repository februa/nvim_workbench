#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
launch_dir="${1:-${PWD}}"

if [[ ! -d "${launch_dir}" ]]; then
  echo "Project directory does not exist: ${launch_dir}" >&2
  exit 1
fi

launch_dir="$(cd "${launch_dir}" && pwd)"
shift "$(( $# > 0 ? 1 : 0 ))"

# shellcheck disable=SC1091
source "${repo_dir}/scripts/project-context.sh"
if ! workbench_resolve_project_context "${launch_dir}"; then
  echo "${WORKBENCH_CONTEXT_ERROR}" >&2
  exit 1
fi
project_dir="${WORKBENCH_PROJECT_DIR}"

external_mounts=()
while [[ "${1:-}" == "--workbench-bind" ]]; do
  if [[ $# -lt 3 ]]; then
    echo "--workbench-bind requires a host source and container target" >&2
    exit 1
  fi
  external_mounts+=("${2}:${3}")
  shift 3
done
if [[ "${1:-}" == "--" ]]; then
  shift
fi

set -a
# Resolved from this script's canonical repository path.
# shellcheck disable=SC1091
source "${repo_dir}/versions.env"
set +a

export PROJECT_DIR="${project_dir}"
compose_run_args=(run --quiet --rm --workdir "${WORKBENCH_CONTAINER_CWD}")
if [[ -n "${WORKBENCH_HOST_PYTHON_ENV}" ]]; then
  compose_run_args+=(
    --volume "${WORKBENCH_HOST_PYTHON_ENV}:/workspace/.venv:ro"
    --env NVIM_WORKBENCH_PYTHON_ENV=/workspace/.venv
  )
fi
if (( ${#external_mounts[@]} > 0 )); then
  for mount in "${external_mounts[@]}"; do
    compose_run_args+=(--volume "${mount}")
  done
fi
if [[ -n "${SSH_CONNECTION:-}" || -n "${SSH_TTY:-}" ]]; then
  compose_run_args+=(--env NVIM_NOTTYFAST=1)
elif [[ -n "${NVIM_NOTTYFAST:-}" ]]; then
  compose_run_args+=(--env "NVIM_NOTTYFAST=${NVIM_NOTTYFAST}")
fi

docker compose --project-directory "${repo_dir}" --file "${repo_dir}/compose.yaml" \
  "${compose_run_args[@]}" editor "$@"
