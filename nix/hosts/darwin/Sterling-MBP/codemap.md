# nix/hosts/darwin/Sterling-MBP/

## Responsibility
Host-specific nix-darwin module for the **Sterling-MBP** machine (Apple Silicon MacBook Pro, `aarch64-darwin`). Defines the macOS system-level configuration: host identity, user account, dock-pinned applications, and Homebrew-managed packages that complement the Nix package set.

## Design
- **Module pattern**: A standard Nix module accepting `{ pkgs, username, hostname, ... }` from the flake's `specialArgs`.
- **Composition over inheritance**: Imports three layers — shared modules (`../../../modules/common`), Darwin platform modules (`../../../modules/darwin`), and this host's `./homebrew.nix`.
- **Mixed package management**: Combines Nix-managed packages (via shared/darwin modules) with Homebrew-managed GUI apps and CLI tools (via `nix-homebrew` flake input, configured in `flake.nix`). Homebrew `onActivation.cleanup = "none"` — bundle cleanup can try to remove libraries still needed by installed formulae and abort activation, so unwanted packages are cleaned up manually.
- **Lix, not Determinate Nix**: Determinate Nix is no longer used. `nix.package = pkgs.lixPackageSets.stable.lix` comes from the shared `modules/common/nix-daemon.nix` (imported here via `../../../modules/common`); `nix.enable` is intentionally not set, so the nix-darwin module does not manage the daemon.
- **mac-app-util integration**: The `mac-app-util` flake input now follows `nixpkgs-darwin` (the independent pin was removed 2026-07 after the SBCL 2.6.0 build failure could not be reproduced). Its Darwin module and Home Manager module are imported in `mkDarwin`.

## Files
| File | Role |
|------|------|
| `default.nix` | Host module entry point. Imports shared/Darwin modules, sets `networking.hostName`, `networking.computerName`, `users.users.sirwayne`, `nix.settings.trusted-users`, and `system.defaults.dock.persistent-apps`. |
| `homebrew.nix` | Homebrew configuration: enables Homebrew, sets `onActivation.upgrade = true` and `onActivation.cleanup = "none"`; defines `taps`, `brews`, and `casks`. Only `anomalyco/tap` is tapped (for the `hex` cask, because Hex's Nix package is Linux-only); its cask entry is tap-qualified and nix-darwin emits `trusted: true` for it automatically. |

## Key Configuration Options
| Option | Value / Effect |
|--------|---------------|
| `networking.hostName` | `"Sterling-MBP"` (from flake's `hostname` arg) |
| `networking.computerName` | `"Sterling-MBP"` |
| `users.users.sirwayne.home` | `"/Users/sirwayne"` |
| `nix.settings.trusted-users` | `[ "sirwayne" ]` |
| `system.defaults.dock.persistent-apps` | Ordered list of 13 apps (Apps, Zen Browser, Ghostty, Zed, VS Code, IntelliJ IDEA, OpenCode 2, Hermes, ChatGPT, Obsidian, Discord, Spotify, System Settings). Ghostty, `OpenCode 2.app` and `ChatGPT.app` are referenced from their nix store paths (`pkgs.ghostty-bin`, `llm.opencode2-desktop`, `llm.chatgpt`); Hermes is the manually installed `/Applications/Hermes.app` (not Homebrew/Nix managed). Claude and Antigravity/Antigravity IDE were removed from the dock 2026-12-12. |
| `homebrew.enable` | `true` |
| `homebrew.onActivation.cleanup` | `"none"` — bundle cleanup is disabled; uninstall unwanted formulae/casks manually |
| `homebrew.onActivation.extraEnv` | not set — the deprecated `HOMEBREW_NO_REQUIRE_TAP_TRUST` escape hatch was replaced by nix-darwin's first-class `trusted` option |
| `homebrew.taps` | `anomalyco/tap` — added 2026-11-16 for the `hex` cask (Hex's Nix package is Linux-only). `felixkratz/formulae` was dropped 2026-11 once `borders` and `sketchybar` both moved to Nix |
| `homebrew.brews` | kafka, mole, media-control, scrcpy, nss — `sketchybar`, `lua` and `borders` were removed 2026-11: the first two come from Home Manager via `programs.sketchybar`, and `borders` is `pkgs.jankyborders` from `home/darwin/packages.nix` (same 1.9.0 CLI). `media-control` is the one deliberate brew dependency. |
| `homebrew.casks` | raycast, scroll-reverser, sf-symbols, font-sf-mono, font-sf-pro, orbstack, localsend, intellij-idea, zed, google-drive, adobe-acrobat-reader, android-platform-tools, kde-connect, `anomalyco/tap/hex` — `warp` and `karabiner-elements` were dropped 2026-11. The `hex` cask is the only tap-qualified entry (Hex has no `aarch64-darwin` Nix package); Homebrew 6.x's `HOMEBREW_REQUIRE_TAP_TRUST` is satisfied by nix-darwin's default `trusted = true` on cask entries, so no `trust.taps`/`extraEnv` escape hatch is set |

## Flake-level Configuration (in `mkDarwin`, not in this module)
- Nix daemon binary is Lix (`nix.package` from shared `modules/common/nix-daemon.nix`); `nix.enable` is not set (Determinate Nix no longer used)
- `mac-app-util.darwinModules.default` — provides macOS application utilities via nix-darwin module
- `nix-homebrew.darwinModules.nix-homebrew` — installs and manages Homebrew
- `homebrew.autoMigrate = true`, `enableRosetta = true`

## Flow
`just darwin` → `nh darwin switch` → evaluates `darwinConfigurations."Sterling-MBP"` from flake → `mkDarwin` composes host module + shared modules + platform modules + flake-input modules → applies to nix-darwin → updates system.

## Integration
- **Imports**: `../../../modules/common` (nix-core, apps), `../../../modules/darwin` (system defaults, security), `./homebrew.nix`.
- **Consumer**: `nix/flake.nix`'s `mkDarwin` call with `hostname = "Sterling-MBP"`.
- **Home Manager**: Home Manager for Darwin runs via `home-manager-darwin` flake input, with configs from `nix/home/` and `nix/home/darwin/`.
- **Sketchybar**: installed and configured entirely by Home Manager — `programs.sketchybar` in `nix/home/darwin/sketchybar.nix` owns the binary, the Lua runtime, the SbarLua module and the launchd agent, with the Lua tree at the repo-root `sketchybar/` linked out-of-store to `~/.config/sketchybar`. Log files live in `~/Library/Logs/sketchybar/` and are rotated by `/etc/newsyslog.d/sketchybar.conf` (from `nix/modules/darwin/system.nix`). **AeroSpace is likewise no longer a cask** — it is installed and configured by Home Manager (`nix/home/darwin/aerospace.nix`, `programs.aerospace`), and its `borders` helper is `pkgs.jankyborders` from `nix/home/darwin/packages.nix`.
