# nix/

## Responsibility

Central configuration root for the flake-based Nix system. Owns the entry point (`flake.nix`), linter/formatter configuration (`.editorconfig`, `.pre-commit-config.yaml`), and the directory tree consumed by the flake outputs — Home Manager user profiles, host-level system modules, reusable Nix modules, and custom package derivations. Task recipes live in the repo-root `justfile` (which sets `working-directory := "nix"`).

## Design

- **Flake-as-Orchestrator**: `flake.nix` is the single entry point. All meaningful outputs (system configurations, home-manager configs, formatter definitions) are declared in its `outputs` block. The flake does not call out to external build scripts; the repo-root `justfile` recipes are convenience wrappers around `nh` (Nix Helper) commands and `nix flake update`.
- **Helper-function abstraction layer (`mkSpecialArgs`, `mkHomeManagerConfig`, `mkSystem`, `mkDarwin`)** reduces duplication across the two active hosts. These functions inject common `specialArgs`/`extraSpecialArgs` (username, hostname, inputs) and wire up mandatory infrastructure modules (`home-manager`; plus `mac-app-util` and `nix-homebrew` on Darwin) so host-level configs only need to specify their own imports. `mkSpecialArgs` returns `inputs // { username, hostname, inputs }`, so *every* flake input is also available as a module argument by name, and `inputs` itself is re-exported under its own key (the flake's `inputs` attrset has no `inputs` member — `inherit inputs` is what makes `{ inputs, ... }` work in modules such as `home/ai/*.nix`).
- **Platform-separated nixpkgs inputs**: Two nixpkgs channels — `nixpkgs` (nixos-unstable, heavy with NixOS tests) for NixOS and `nixpkgs-darwin` (nixpkgs-unstable, lighter) for Darwin. The former `nixpkgs-stable-nixos`/`nixpkgs-stable-darwin` inputs and the `pkgs-stable` specialArg were removed 2026-12-12 (zero consumers); `extraArgs` went with them, so there is now exactly one wiring path for module arguments.
- **Module Composition pattern**: Each host output assembles a module list by concatenating its own host module with shared infrastructure modules. The `mkHomeManagerConfig` call is injected as one of those modules, making Home Manager a first-class participant in the system module stack.
- **Input pinning / follow-edges**: `nixpkgs` tracks `nixos-unstable` **unpinned** (the brief `e2587ca` pin was dropped 2026-08-29 alongside hy3). `darwin`, `mac-app-util`, and `home-manager-darwin` follow `nixpkgs-darwin`; `home-manager` and `lanzaboote` follow `nixpkgs`; `hex` follows both `nixpkgs` and `home-manager`. `mac-app-util`'s transitive `cl-nix-lite → flake-parts → nix-community/nixpkgs.lib` also follows `nixpkgs-darwin` (2026-11-16) — that pinned 2025-12 lib was the sole source of Lix's `or`-as-identifier deprecation warnings (see AGENTS.md). `lanzaboote` is pinned to tag `v1.2.0` (bumped 2026-11-16 from v1.1.0; see AGENTS.md). **No Hyprland plugin pins remain** — hy3 was removed 2026-08-29 in favour of Hyprland's built-in `dwindle` layout. The temporary `typescript-language-server` `pnpmDeps` overlay in `hosts/nixos/kirby/default.nix` (added for NixOS/nixpkgs#572951) was **removed 2026-11-11** once nixpkgs moved past merge `eabfbbcf` — keeping it any longer actively broke the 6.0.3 build (`ERR_PNPM_NO_OFFLINE_TARBALL` for vitest@5.0.5).
- **Lix on Darwin**: not managed by the flake. The daemon binary comes from the shared `modules/common/nix-daemon.nix` (`nix.package = pkgs.lixPackageSets.stable.lix`), and `nix.enable` is left at its `true` default, so nix-darwin *does* own the daemon's launchd job (`org.nixos.nix-daemon`) and the nested `nix.package` is what makes it run Lix. Determinate Nix is no longer used anywhere.

## Flow

1. **User runs `just darwin` (or `just nixos`)** → the root `justfile` delegates to `nh darwin switch . -H Sterling-MBP` (or `nh os switch . -H kirby`).
2. **`nh` evaluates the flake** → loads `flake.nix`, resolves all inputs (nixpkgs, nixpkgs-darwin, darwin, home-manager, etc.), and invokes the matching output.
3. **For `Sterling-MBP` (Darwin)** → `mkDarwin` is called with `hostname = "Sterling-MBP"`, module list `[ ./hosts/darwin/Sterling-MBP ]`, and home imports `[ ./home ./home/darwin mac-app-util.homeManagerModules ]`.
   - `mkDarwin` appends: `mac-app-util.darwinModules.default` + `home-manager-darwin.darwinModules.home-manager` + `mkHomeManagerConfig(...)` + `nix-homebrew.darwinModules.nix-homebrew` (plus an inline homebrew block: `enable = true`, `enableRosetta = true`, `user = username`, `autoMigrate = true`).
   - `mkHomeManagerConfig` creates the `home-manager` submodule with `extraSpecialArgs` built by `mkSpecialArgs`.
4. **For `kirby` (NixOS)** → `mkSystem` is called with `hostname = "kirby-machine"`, `system = "x86_64-linux"`, modules `[ ./hosts/nixos/kirby lanzaboote.nixosModules.lanzaboote ]`, home imports `[ ./home ./home/nixos/kirby ]`, and extra args carrying `zen-browser` and `llm-agents`.
   - `mkSystem` appends: `home-manager.nixosModules.home-manager` + `mkHomeManagerConfig(...)`.
5. **Home Manager evaluates** → `extraSpecialArgs` make `username`, `hostname` and `inputs` (plus every flake input by name) available to every Home Manager module. The user's `home.nix` and platform-specific configs are imported.
6. **Formatter outputs** → `nix fmt` invokes `nixfmt-tree` from the appropriate nixpkgs for each platform.

## Integration

- **`justfile`** (consumer, repo root): Wraps `nh darwin switch`, `nh os switch`, `nh clean all`, `nix flake update`, `statix`, `nix fmt`. Sets `working-directory := "nix"`, so it is runnable from the repo root or any subdirectory. The `clean` recipe includes a Tahoe `com.apple.macl` workaround that prunes stale `.app` store paths via `rm -rf` before GC — see AGENTS.md for the full story.
- **`.editorconfig`**: Enforces 2-space indentation for `*.nix`, LF line endings, UTF-8, trailing-newline, and trim-trailing-whitespace.
- **`.pre-commit-config.yaml`**: Local hooks run `treefmt` (nixfmt-tree) and `statix check .` on Nix files; generic hooks from `pre-commit-hooks` v6.0.0 handle trailing-whitespace, end-of-file-fixer, check-yaml, check-json. Activated by `pre-commit install` in `nix/`.
- **`home/`** (dependency): Home Manager module tree consumed by `mkHomeManagerConfig`. Contains shared profile (`default.nix`, `packages.nix`, `zsh.nix`, `git.nix`, `neovim.nix`, `oh-my-posh.nix`, `yazi.nix`, `tmux.nix`, `ai/`) and platform-specific directories (`darwin/`, `nixos/`).
- **`hosts/`** (dependency): Host-level NixOS (`hosts/nixos/kirby/`) and Darwin (`hosts/darwin/Sterling-MBP/`) system modules, referenced directly in the host output declarations.
- **`modules/`** (dependency): Reusable Nix modules organized by scope (`common/`, `darwin/`, `home/`, `nixos/`).
- **`pkgs/`** (dependency): Custom package derivations available via `pkgs.callPackage`.
- **`flake.lock`**: Pinned dependency manifest, updated via `nix flake update`.
- **`home/ai/opencode.nix`** (consumer): Takes the `llm-agents` flake input via `extraSpecialArgs` on NixOS and wraps `llm-agents.packages.${system}.opencode2` (OpenCode 2.x, the npm `@opencode/cli` line) in a `symlinkJoin` that adds the `bin/opencode` alias — the package ships only `bin/opencode2`.
- **External inputs**: `nixpkgs`, `nixpkgs-darwin`, `darwin`, `mac-app-util`, `nix-homebrew`, `home-manager`, `home-manager-darwin`, `zen-browser`, `lanzaboote`, `llm-agents`, `hex`. (`determinate` and `hy3` were removed; see AGENTS.md "Known Pinning / Overrides".)
- **`home/nixos/kirby/hex.nix`** (consumer): Imports `hex.homeManagerModules.hex` from the Linux-only `hex` flake input and enables `programs.hex` (autostart + `installModel`, `systemdTarget = "graphical-session.target"`). No `nix profile` entry exists; the input follows `nixpkgs` so Hex shares kirby's glibc (see AGENTS.md "Known Pinning / Overrides").
