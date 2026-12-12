# Nix Dotfiles

Personal Nix-based system configuration for two machines, built on Nix flakes with Home Manager.

| Flake output | Host | Platform | Notes |
| --- | --- | --- | --- |
| `darwinConfigurations."Sterling-MBP"` | `Sterling-MBP` | `aarch64-darwin` | nix-darwin + nix-homebrew + mac-app-util |
| `nixosConfigurations."kirby"` | `kirby` | `x86_64-linux` | lanzaboote secure boot, uwsm-managed Hyprland |

Note: kirby's **system** hostname is `kirby-machine` while its flake attribute is `kirby`. The `hostname` specialArg visible inside modules is `kirby-machine`.

## 🚀 Features

- Declarative system + user configuration for Darwin and NixOS from one flake
- Home Manager for every user-level setting (dotfiles, packages, services, launchd/systemd units)
- Per-platform nixpkgs inputs so Darwin does not pay for NixOS tests
- Reusable modules under `modules/`, plus host-local files under `hosts/` and `home/`
- Neovim (LazyVim) and OpenCode configs stowed from the repo into `~/.config`

## 📋 Prerequisites

- [Nix](https://nixos.org/download.html) with flakes enabled (`nix-command`, `flakes`)
- [Home Manager](https://github.com/nix-community/home-manager) — a flake input, not installed globally
- macOS: [nix-darwin](https://github.com/LnL7/nix-darwin) — a flake input
- [just](https://github.com/casey/just) for the recipes below

## 🏗️ Project Structure

This file lives in the flake root (`nix/`); the `justfile` is one level up at the repo root and always executes in `nix/`.

```
nix/
├── flake.nix               # Inputs + the mkSpecialArgs/mkSystem/mkDarwin helpers
├── flake.lock
├── hosts/
│   ├── darwin/Sterling-MBP/   # default.nix (system), homebrew.nix
│   └── nixos/kirby/           # boot, desktop, hardware(-configuration), howdy,
│                              # networking, openrgb, packages, secure-boot
├── home/                   # Home Manager: shared modules at the top level
│   ├── default.nix         # base (username, stateVersion, imports)
│   ├── packages.nix        # shared packages, grouped by category
│   ├── zsh.nix  tmux.nix  git.nix  yazi.nix  neovim.nix  oh-my-posh.nix
│   ├── ai/                 # claude-code, codex, opencode, antigravity, mcp
│   ├── darwin/             # aerospace, sketchybar, packages
│   └── nixos/kirby/        # hyprland, ashell, rofi, theme, swaync, hex,
│                           # zen-browser, kde, apps, packages
├── modules/
│   ├── common/             # nix-core, nix-daemon, apps
│   ├── darwin/             # system, security
│   ├── nixos/              # hyprland, podman, flatpak, nix-ld, 1password, …
│   └── home/gui.nix        # shared Ghostty base config
├── pkgs/                   # custom derivations via callPackage
├── docs/                   # historical handoffs and notes
└── README.md
```

### Structure Principles

- **Top-level `home/*.nix`**: imported by both hosts
- **`home/darwin/`, `home/nixos/kirby/`**: host-specific, imported by the host's flake output
- **`modules/`**: reusable modules that must be imported explicitly
- **`hosts/`**: system-level configuration only; user settings belong in `home/`

## 🛠️ Usage

Run from the repo root or any subdirectory — the recipes always execute in `nix/`:

```bash
just darwin   # rebuild Sterling-MBP via nh darwin switch
just nixos    # rebuild kirby via nh os switch
just update   # nix flake update
just clean    # prune dead .app store paths, then garbage collect
just lint     # statix + deadnix
just format   # nixfmt-tree
just check    # nix flake check (formatting, statix, deadnix, custom package)
just          # list all recipes
```

### Manual reboots

If `nh` is unavailable:

```bash
# macOS
darwin-rebuild switch --flake .#Sterling-MBP

# NixOS
sudo nixos-rebuild switch --flake .#kirby
```

Dry runs are `darwin-rebuild dry-run --flake .#Sterling-MBP` and `sudo nixos-rebuild dry-run --flake .#kirby`.

## 🔧 Customization

### Adding packages

1. **All hosts**: `home/packages.nix` (grouped by category)
2. **One platform**: `home/darwin/packages.nix`, or `home/nixos/kirby/packages.nix` / `apps.nix`
3. **System-wide**: `hosts/nixos/kirby/packages.nix`, or `modules/common/apps.nix`
4. Prefer a `programs.*` / `services.*` option over a raw package when one exists — several previously hand-listed packages are now provided by their modules.

### Adding a host

1. `hosts/nixos/<host>/` (or `hosts/darwin/<host>/`) with a `default.nix`
2. `home/nixos/<host>/` for user config
3. Add a `mkSystem` / `mkDarwin` call in `flake.nix`

## 🔍 Code Quality

Pre-commit runs the fast checks; `just check` runs the full flake gate:

```bash
cd nix
pre-commit install            # once
pre-commit run --all-files    # run manually

just lint                     # statix + deadnix
just format                   # nixfmt-tree
just check                    # nix flake check
```

- **Formatting**: `nixfmt-tree` via `nix fmt` / the `formatter` output (pre-commit and `checks`)
- **Linting**: `statix` (anti-patterns, pre-commit) and `deadnix` (unused bindings, `checks` + `just lint`)
- **Hygiene**: trailing whitespace, end-of-file, YAML/JSON validation (pre-commit)
- `deadnix` needs the `deadnix` package from `home/packages.nix`, so `just lint` requires an active generation that includes it; `just check` does not.
- `nix flake check` also evaluates the custom derivation in `pkgs/`, so a stale FOD hash fails there instead of at switch time

## 📁 Dotfile Stow

`~/.config` links are handled two ways:

- **stow** (`.stowrc`, target `~/.config`): `nvim/` and `opencode/`
- **Home Manager**: `sketchybar/` via `xdg.configFile`, as an out-of-store symlink because the Lua tree compiles helpers at runtime

```bash
stow nvim opencode
```

`.stowrc` ignores `nix/`, `archive/`, repo-level docs/agent files, and the two Home Manager-owned files inside `opencode/` (`opencode.json`, `cli.json`).

## 📚 Additional Documentation

- `AGENTS.md` (repo root) — agent-facing conventions, host gotchas, known issues
- `codemap.md` files — per-directory maps, including one beside this README
- `docs/` — historical handoffs and debugging notes

## 📝 License

No license file is included; this is a personal configuration, not a redistributable project.

## ⚠️ Disclaimer

Tailored to specific hardware and personal preferences. Read before applying to your own machine.
