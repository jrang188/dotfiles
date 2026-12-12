# nix/modules/darwin/

## Responsibility
macOS-specific nix-darwin system modules that configure system preferences, security (Touch ID), and the Darwin timer overlay on the shared Nix daemon config. These modules only activate on Sterling-MBP (Darwin).

## Design
- **Aggregation entry point**: `default.nix` is an **import list** (`system.nix`, `security.nix`) plus a small platform timer overlay for the shared `nix-daemon.nix`. The old inline `nixpkgs.config` block lived in `insecure-packages.nix`, which was deleted 2026-12-12 (see Flow step 4).
- **Lix on Darwin**: `nix.package = pkgs.lixPackageSets.stable.lix` lives in the **shared** `modules/common/nix-daemon.nix`, not here. The host config no longer relies on the Determinate Nix installer; `nix.enable` is left at its `true` default, so nix-darwin manages the daemon and the nested `nix.package` is what makes it Lix.
- **No module option declarations**: The files assign nix-darwin option values directly without defining custom options. The module interface is purely the nix-darwin options namespace.

## Flow
1. `hosts/darwin/Sterling-MBP/default.nix` imports `../../../modules/darwin`.
2. Nix resolves to `modules/darwin/default.nix`, which imports `./system.nix` and `./security.nix`.
3. The shared `modules/common/nix-daemon.nix` (imported via `common`) sets `nix.package` (Lix), `auto-optimise-store`, and GC policy. `default.nix` overlays only the Darwin timer syntax:
   - `nix.gc.interval` — weekly automatic GC on Sunday at 03:00.
4. **No insecure-package permits.** `modules/darwin/insecure-packages.nix` was deleted 2026-12-12. It only allowed `pnpm-9.15.9`, which no longer exists in nixpkgs, and `permittedInsecurePackages` is not even a config field in the pinned rev (`pkgs.config` has `allowUnfreePackages` but no permit list), so it was inert. Same removal happened in `hosts/nixos/kirby/default.nix`.
5. **No `nix.optimise.interval`.** It was deleted in the same pass: `nix.optimise.automatic` defaults to `false` and the launchd job is gated on it, so the interval could never fire, while `auto-optimise-store` already dedupes on the fly.
6. `system.nix` sets `system.stateVersion = 5`, `system.primaryUser`, dock preferences (autohide off, tilsize 24, no recents, disable bottom-right hot corner), key repeat rate, installs `sketchybar-app-font`, and writes `/etc/newsyslog.d/sketchybar.conf` to rotate the launchd-captured sketchybar stdout/stderr logs.
7. `security.nix` enables Touch ID for sudo via `security.pam.services.sudo_local` with `enable`, `touchIdAuth`, and `reattach` all set to `true`.

## Integration
- **Depends on**: `pkgs`, `username` (passed as function arguments from the host config).
- **Imported by**: `hosts/darwin/Sterling-MBP/default.nix`.
- **Also consumed (via common)**: `modules/common` is separately imported by the host for cross-platform settings, including the shared `nix-daemon.nix`.
- **Key option interactions**:
  - `nix.enable` is left at its `true` default, so the nix-darwin module does own the daemon's lifecycle; `nix.package` (Lix, from shared `nix-daemon.nix`) supplies the binary it runs.
  - `fonts.packages` from `system.nix` is additive with the font list from `modules/common/nix-core.nix`.

### Module: `default.nix`
- **Purpose**: Pure import aggregator + Darwin timer overlay on the shared `nix-daemon.nix`.
- **Key assignments**:
  - Imports `./system.nix`, `./security.nix`.
  - `nix.gc.interval = { Weekday = 0; Hour = 3; Minute = 0; }` — Sunday 03:00.
  - The Lix package, `auto-optimise-store`, `gc.automatic`, and `gc.options` are **not** set here — they come from the shared `modules/common/nix-daemon.nix`.

### Module: `system.nix`
- **File**: `modules/darwin/system.nix`
- **Purpose**: macOS system state, primary user, dock configuration, keyboard repeat, activation scripts, fonts, sketchybar log rotation.
