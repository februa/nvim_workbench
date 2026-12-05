#!/usr/bin/env bash
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${repo_dir}/scripts/project-context.sh"

fixture_dir="$(mktemp -d /tmp/nvim-workbench-context.XXXXXX)"
fixture_dir="$(cd "${fixture_dir}" && pwd -P)"
cleanup() {
  rm -rf "${fixture_dir}"
}
trap cleanup EXIT

mkdir -p "${fixture_dir}/standard/.venv" "${fixture_dir}/standard/src"
touch "${fixture_dir}/standard/pyproject.toml" "${fixture_dir}/standard/uv.lock"
workbench_resolve_project_context "${fixture_dir}/standard/src"
test "${WORKBENCH_PROJECT_DIR}" = "${fixture_dir}/standard"
test "${WORKBENCH_CONTAINER_CWD}" = "/workspace/src"
test "${WORKBENCH_HOST_PYTHON_ENV}" = "${fixture_dir}/standard/.venv"

mkdir -p "${fixture_dir}/workspace/.venv" "${fixture_dir}/workspace/packages/demo/src"
touch "${fixture_dir}/workspace/pyproject.toml" "${fixture_dir}/workspace/uv.lock"
touch "${fixture_dir}/workspace/packages/demo/pyproject.toml"
workbench_resolve_project_context "${fixture_dir}/workspace/packages/demo/src"
test "${WORKBENCH_PROJECT_DIR}" = "${fixture_dir}/workspace"
test "${WORKBENCH_CONTAINER_CWD}" = "/workspace/packages/demo/src"
test "${WORKBENCH_HOST_PYTHON_ENV}" = "${fixture_dir}/workspace/.venv"

mkdir -p "${fixture_dir}/centralized/environment" "${fixture_dir}/centralized/project"
touch "${fixture_dir}/centralized/project/pyproject.toml" "${fixture_dir}/centralized/project/uv.lock"
ln -s "${fixture_dir}/centralized/environment" "${fixture_dir}/centralized/project/.venv"
workbench_resolve_project_context "${fixture_dir}/centralized/project"
test "${WORKBENCH_HOST_PYTHON_ENV}" = "${fixture_dir}/centralized/environment"

mkdir -p "${fixture_dir}/external-environment"
NVIM_WORKBENCH_PYTHON_ENV="${fixture_dir}/external-environment" \
  workbench_resolve_project_context "${fixture_dir}/standard"
test "${WORKBENCH_HOST_PYTHON_ENV}" = "${fixture_dir}/external-environment"
test "${WORKBENCH_PYTHON_ENV_SOURCE}" = "NVIM_WORKBENCH_PYTHON_ENV"

if NVIM_WORKBENCH_PYTHON_ENV="${fixture_dir}/missing" \
  workbench_resolve_project_context "${fixture_dir}/standard"; then
  echo "missing explicit Python environment was accepted" >&2
  exit 1
fi
test -n "${WORKBENCH_CONTEXT_ERROR}"

echo "Project context checks: OK"
