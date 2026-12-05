#!/usr/bin/env bash
set -euo pipefail
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fixture="$(mktemp -d /tmp/nvim-workbench-launchers.XXXXXX)"
trap 'rm -rf "${fixture}"' EXIT
mkdir -p "${fixture}/bin" "${fixture}/project/.venv" "${fixture}/native/current/config/nvim"
touch "${fixture}/project/uv.lock" "${fixture}/native/current/config/nvim/.ready"
cat > "${fixture}/bin/brew" <<'STUB'
#!/bin/bash
printf '%s\n' "$FIXTURE"
STUB
cat > "${fixture}/bin/nvim" <<'STUB'
#!/bin/bash
printf '%s\n' "$PWD" "$NVIM_WORKBENCH_PYTHON_ENV" "$@" > "$FIXTURE/native-args"
STUB
cat > "${fixture}/bin/docker" <<'STUB'
#!/bin/bash
printf '%s\n' "$*" >> "$FIXTURE/docker-calls"
STUB
cat > "${fixture}/bin/zellij" <<'STUB'
#!/bin/bash
[[ "$1" == list-sessions ]] && exit 0
printf '%s\n' "$DEV_EDITOR_BACKEND" "$@" > "$FIXTURE/zellij-args"
STUB
chmod +x "${fixture}/bin/"*
export FIXTURE="${fixture}" PATH="${fixture}/bin:${PATH}"
export NVIM_WORKBENCH_NATIVE_ROOT="${fixture}/native"
unset ZELLIJ DEV_SESSION_NAME NVIM_WORKBENCH_NATIVE_BIN NVIM_WORKBENCH_PYTHON_ENV UV_PROJECT_ENVIRONMENT
cd "${fixture}/project"
"${repo_dir}/bin/nvim" "${fixture}/new file.txt" '+set number'
python3 - <<'PY'
import os, pathlib
root = pathlib.Path(os.environ['FIXTURE'])
actual = (root / 'native-args').read_text().splitlines()
assert actual == [str(root/'project'), str((root/'project/.venv').resolve()), str(root/'new file.txt'), '+set number'], actual
PY
"${repo_dir}/bin/dev"
test ! -e "${fixture}/docker-calls"
native_session="$(sed -n '3p' "${fixture}/zellij-args")"
test "$(head -1 "${fixture}/zellij-args")" = native
"${repo_dir}/bin/dev" --docker
docker_session="$(sed -n '3p' "${fixture}/zellij-args")"
test "${native_session}" != "${docker_session}"
test "${#native_session}" -le 21
test "$(head -1 "${fixture}/zellij-args")" = docker
test -s "${fixture}/docker-calls"
echo 'Native/Docker launcher checks: OK'
