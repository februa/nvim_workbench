# nvim-workbench

Neovim runs directly on macOS, with the existing pinned plugins and key mappings.
The Docker editor remains available as an explicit alternative.

| Command | Editor |
| --- | --- |
| `nvim [files...]` | Native macOS Neovim with workbench configuration |
| `dev [PROJECT_DIR]` | zellij workspace using native Neovim |
| `nvim-docker [files...]` | Original Docker editor |
| `dev --docker [PROJECT_DIR]` | zellij workspace using Docker Neovim |
| `dev --rebuild [PROJECT_DIR]` | Rebuild Docker image and open Docker workspace |

## Native installation

In a Python buffer, press `Space r r` to save and run the file in a bottom terminal.
The runner uses `NVIM_WORKBENCH_PYTHON_ENV` (the environment shown by
`:WorkbenchPython`), then the project's `.venv`, or `python3` if neither is configured.
It runs from the project root and reuses the output window on subsequent runs.
Terminal mode supports `input()` and `Ctrl+C`. Press `Esc` twice to return to normal
mode, then `q` to hide the output or `Space r r` to run again after the process exits.
Running again while a process is active focuses its terminal without starting another.

Install Apple's Command Line Tools (`xcode-select --install`) if needed, then:

```bash
brew install neovim deno tree-sitter-cli lua-language-server pyright ruff stylua ripgrep fd shellcheck
./scripts/setup-native.sh
./scripts/install-dev-command.sh
```

The native launcher calls Homebrew's Neovim by absolute path, so the existing
`~/.local/bin/nvim` link can stay in place without recursing or invoking Docker.
Keep `~/.local/bin` before Homebrew in PATH. `nvim-docker` uses the original launcher.
`NVIM_WORKBENCH_NATIVE_BIN` can select another native executable.

Setup copies configuration into a new generation under
`~/.local/share/nvim-workbench/native/generations/`, installs the exact plugin revisions
in `core.tsv` and `plugins.toml`, generates dpp state, compiles macOS Tree-sitter
parsers, and checks ddu in both font modes. Only a successful build changes `current`.
Old generations remain available.

For everyday Lua settings (such as `tabstop`, indentation, or mappings), edit
`config/nvim/` and run:

```bash
./scripts/update-native-config.sh
```

Restart Neovim afterward. This copies configuration into the active generation without
installing plugins, downloading dependencies, or compiling parsers. It checks Lua syntax
and synchronous configuration loading against the installed plugins; a failed load restores
the previous configuration. Close running editors before updating to avoid mixing configurations.
Changes under `config/nvim/dpp/` require `./scripts/setup-native.sh` instead.
Asynchronous plugin behavior is not covered by this lightweight check.
`NVIM_WORKBENCH_NATIVE_ROOT` overrides this installation root.

Each generation includes `manifest.txt` with tool versions and plugin commits.
To prevent ordinary Homebrew upgrades from changing the editor tools:

```bash
brew pin neovim deno tree-sitter-cli lua-language-server pyright ruff stylua ripgrep fd shellcheck
```

Native tools are managed by Homebrew; this is not a self-contained frozen OS image.
Homebrew dependencies and Apple's clangd can still change. The preserved Docker
archive is the self-contained fallback. Unpin tools explicitly when upgrading them,
then rerun setup and verify the new generation.

## Daily use

```bash
nvim .
nvim ~/somewhere/new-file.py
dev
nvim-docker .
dev --docker
```

Native Neovim retains the launch directory and receives paths unchanged. It can open
existing or new files anywhere your macOS account can access, including after startup.
The launcher discovers uv environments using the existing project resolver and passes
the actual host Python path to Pyright. `NVIM_WORKBENCH_PYTHON_ENV`,
`UV_PROJECT_ENVIRONMENT`, and project `.venv` are supported.
`:WorkbenchPython` shows the environment; `:WorkbenchPythonRestart` refreshes Pyright.

Native cache and ShaDa live under the native root's `cache/` and `state/` directories.
Docker ShaDa remains in `nvim-workbench-shada`; histories are not merged because Docker
uses `/workspace` paths. Your regular `~/.config/nvim` is not overwritten.
Local native clipboard integration uses macOS; SSH and Docker use OSC 52.
Set `NVIM_NERD_FONT=1` to enable icons in either backend.

`dev` keeps the host Codex, Git, and Test tabs for Git workspaces and an editor-only
layout elsewhere. Native sessions have a different generated name from Docker sessions,
so an existing Docker session is not reused accidentally. If setting `DEV_SESSION_NAME`
explicitly, use different names for the two backends. Detach from an old session and
run `dev` again to use the native editor.

## Docker preservation and checks

The Dockerfile, Compose configuration, image export/import scripts, and original
launcher remain available. The current image was exported under `artifacts/` as
`nvim-workbench-2026-07-dpp-candidate.tar.gz`, with SHA-256, metadata, and manifest.
These local archives are ignored by Git; copy them to backup storage for durable retention.
The Docker ShaDa volume remains separate from the image archive.

```bash
./scripts/check.sh
./scripts/import.sh artifacts/nvim-workbench-2026-07-dpp-candidate.tar.gz
```

See [Docker reference](docs/docker.md), [architecture](docs/architecture.md), and
[maintenance](docs/maintenance.md) for Docker build, export, and restore details.
