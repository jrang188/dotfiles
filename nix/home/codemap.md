# nix/home/

## Responsibility

Shared Home Manager configuration root — the base user environment applied to every host (both Darwin and NixOS). Provides common shell, editor, file manager, git, prompt, and package configuration that is platform-agnostic. Acts as the entry point for all Home Manager module imports for both `Sterling-MBP` and `kirby`.

## Design

- **Entry-point module pattern**: `default.nix` is the first Home Manager import for every host (wired in `flake.nix` via `homeImports = [ ./home ... ]`). It establishes a shared baseline before host-specific modules are layered on via `mkMerge` semantics.
- **Flat module composition**: Each concern (zsh, neovim, git, tmux, etc.) lives in its own top-level `.nix` file, imported explicitly by `default.nix` (subdirs `./ai`, plus `./darwin` and `./nixos/<host>` which `flake.nix` imports after this root).
- **Home directory is derived, not guessed**: `home.homeDirectory` is left unset deliberately. Home Manager derives it from `users.users.<name>.home` when it runs as a system module, so both hosts resolve correctly (`/Users/sirwayne`, `/home/sirwayne`) without a platform conditional that could drift.
- **Helper injection via `extraSpecialArgs`**: Receives `username`, `pkgs` and `inputs` from `flake.nix`'s `mkSpecialArgs` / `mkHomeManagerConfig` (every flake input is also available by name). `packages.nix` itself is a plain `{ pkgs, ... }` module with no flake-input dependency; `inputs.llm-agents` is consumed only by the `./ai` subtree.
- **Home Manager state version pinned**: `home.stateVersion = "24.11"` — must only be bumped when breaking changes are adopted.
- **`initContent` carries the imperative shell bits** (`zsh.nix`): prepends `$HOME/.local/bin` to `PATH`, exports `GOPATH=$HOME/go`, appends `/usr/local/go/bin:$GOPATH/bin`, and sources `$HOME/.config/op/plugins.sh` when present. A `brew()` wrapper that fired `sketchybar --trigger brew_update` was removed 2026-11 — nothing ever subscribed to that event. An `opencode` wrapper that injected an explicit `--port` for the oh-my-opencode-slim tmux multiplexer is present but **commented out** (disabled 2026-08-16).
- **No vendored package pins**: the `1password-cli` override (`let _1password-cli = pkgs.callPackage ../pkgs/1password-cli.nix`) was dropped 2026-08-29 once nixpkgs shipped 2.39.0; `nix/pkgs/1password-cli.nix` no longer exists. The single exception is a narrow, time-boxed override that lives inside `neovim.nix` itself (not in `nix/pkgs/`), described below.
- **`debugpy` test-skip override — REMOVED 2026-12-12** (`neovim.nix`): it appended `tests/debugpy/server/test_add_code_to_python_process.py::test_lldb_command` to `disabledTestPaths` on Darwin, because debugpy 1.8.22's bare-`lldb` assertion failed against nixpkgs' `hardcode-lldb.patch` store-path rewrite. [NixOS/nixpkgs#572564](https://github.com/NixOS/nixpkgs/pull/572564) (merged 2026-10-11) fixed it by patching the test assertion too, so the skip is gone and `extraPackages` uses `python314Packages.debugpy` directly. The override had a hidden cost: `overrideAttrs` changed the derivation hash, so debugpy was rebuilt from source on every Darwin generation instead of substituted.
- **Self-maintenance in `default.nix`**: enables `programs.home-manager`, `programs.nh` (weekly `nh clean` with `--keep-since 30d --keep 10 --optimise`), and `programs.direnv` (`nix-direnv` + zsh integration, set in `packages.nix`).

## Flow

1. `flake.nix` calls `mkHomeManagerConfig` with `homeImports = [ ./home ./home/<platform> ]`.
2. `mkHomeManagerConfig` passes `extraSpecialArgs` (username, pkgs, inputs) down to the Home Manager user config.
3. `nix/home/default.nix` is evaluated first — it sets `home.username`/`stateVersion` (leaving `homeDirectory` to be derived) and imports submodules in this order: `zsh.nix`, `neovim.nix`, `yazi.nix`, `git.nix`, `oh-my-posh.nix`, `packages.nix`, `./ai`, `tmux.nix`.
4. Each submodule sets specific `programs.<name>` options, which are merged with host-specific overrides (e.g., `programs.zsh.oh-my-zsh.plugins` gets `"macos"` appended by `nix/home/darwin/default.nix`).
5. The resulting merged attribute set becomes the single Home Manager configuration for the user.

## Integration

- **Flake entry point**: `nix/flake.nix` lines 172–174 (`homeImports = [ ./home ./home/darwin ]`) and 187–189 (NixOS: `[ ./home ./home/nixos/kirby ]`) wire `./home` as the first element of `homeImports`.
- **Consumed by**: `nix/home/darwin/` (imports `modules/home/gui.nix` plus Darwin `packages.nix` and appends `"macos"` to the oh-my-zsh plugin list), `nix/home/nixos/kirby/` (adds NixOS- and host-specific overlays). The former orphaned `nix/home/nixos/wsl/` and `nix/home/ubuntu/` configs have been removed from the tree.
- **External dependency**: `inputs.llm-agents` is used only inside `./ai` (`claude-code.nix` → `.claude-code`, `opencode.nix` → `.opencode2` plus the Darwin-only `.opencode2-desktop`, `codex.nix` → `.codex` and `.chatgpt`); `default.nix` itself contributes no flake-input packages.
- **Shared module dependency**: `nix/modules/home/gui.nix` provides a base `programs.ghostty` config that Darwin and NixOS hosts may import and override.
- **Tmux integration**: `tmux.nix` configures `programs.tmux` with `C-Space` prefix, vi mode, 1-based base index, mouse, focus events, `sensibleOnTop`, `historyLimit = 50000`, `disableConfirmationPrompt` (instant `prefix x`/`&`), `tmux-256color` with RGB/undercurl terminal-features for Ghostty (`set -as terminal-features ",xterm-ghostty:RGB:usstyle"`), `set-clipboard on`, `renumber-windows`, cwd-preserving splits (`|`/`-`/`%`/`"`) and new windows (`c`), `Tab` last-window, `prefix r` config reload, prefix `h/j/k/l` pane selection with repeatable `H/J/K/L` resize, vim copy-mode binds (`v`/`C-v`), and the `vim-tmux-navigator` (prefix-free `C-h/j/k/l` nvim↔pane nav), `yank`, and `tokyo-night-tmux` tmux plugins. `zsh.nix` enables the `"tmux"` oh-my-zsh completion plugin for shell-level tmux integration.
- **Package inventory** (`packages.nix`): `home.packages = with pkgs; [ ... ]` grouped under comment banners — Nix & editor tooling, general utilities, language runtimes (nodejs/uv/python3/go/bun/rustup/JDK-21/gradle/maven), dev tools, and DevOps/cloud CLIs. Recent additions: `sops`, `pdftk`, `mkcert`, `argocd`.
