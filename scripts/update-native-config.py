"""Refresh native configuration while retaining the installed dpp generation."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def files(root):
    return {str(p.relative_to(root)): p.read_bytes() for p in root.rglob('*') if p.is_file()}


def main():
    source = Path(sys.argv[1])
    target = Path(os.environ['XDG_CONFIG_HOME']) / 'nvim'
    if not (target / '.ready').is_file():
        raise RuntimeError('Native installation missing. Run scripts/setup-native.sh first.')
    if files(source / 'dpp') != files(target / 'dpp'):
        raise RuntimeError('Plugin definitions changed. Run scripts/setup-native.sh instead.')
    backup = target.parent / 'nvim.before-config-update'
    if backup.exists():
        raise RuntimeError(f'Previous update backup exists; inspect it before retrying: {backup}')
    with tempfile.TemporaryDirectory(prefix='.config-update-', dir=target.parent) as temp:
        candidate = Path(temp) / 'nvim'
        shutil.copytree(source, candidate)
        (candidate / '.ready').touch()
        env = dict(os.environ, WORKBENCH_CONFIG_CANDIDATE=str(candidate))
        # Compile every Lua file before changing the active configuration.
        syntax = '''local ok, err = pcall(function()
for _, file in ipairs(vim.fn.glob(vim.env.WORKBENCH_CONFIG_CANDIDATE .. '/**/*.lua', false, true)) do
  assert(loadfile(file))
end
end)
if not ok then print(err); vim.cmd('cquit 1') end
vim.cmd('qa!')'''
        subprocess.run([os.environ['WORKBENCH_NATIVE_NVIM'], '--headless', '-u', 'NONE', '-i', 'NONE', '-n',
                        '-c', 'lua ' + syntax], env=env, check=True, timeout=30)
        target.rename(backup)
        try:
            candidate.rename(target)
            # Validate against installed plugins at their original absolute paths.
            check = '''local ok, err = pcall(function()
  dofile(vim.fn.stdpath('config') .. '/init.lua')
end)
if not ok then print(err); vim.cmd('cquit 1') end
vim.cmd('qa!')'''
            subprocess.run([os.environ['WORKBENCH_NATIVE_NVIM'], '--headless', '-u', 'NONE', '-i', 'NONE', '-n',
                            '-c', 'lua ' + check], check=True, timeout=30)
        except BaseException:
            if target.exists():
                shutil.rmtree(target)
            backup.rename(target)
            raise
        shutil.rmtree(backup)
    print('Native configuration updated. Restart Neovim to apply it. Plugins and parsers were retained.')


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, subprocess.SubprocessError) as error:
        print(f'Configuration update failed: {error}', file=sys.stderr)
        sys.exit(1)
