# kirby: KDE Plasma session fails to start (kwin/DRM, unrelated to Hyprland)

**Status:** open — not root-caused, no fix attempted.
**Pre-existing:** reproduced 2026-07-26, before the hy3/uwsm work, and on nixpkgs rev
`e2587ca` (2026-07-23). Removing hy3 or pinning/unpinning `nixpkgs` does not touch it.

## Symptom

Selecting `plasma.desktop` at SDDM starts the session, but every Plasma component
(`plasmashell`, `ksmserver`, `kded6`, `ksplashqml`, …) immediately fails with
"no Qt platform plugin could be initialized". Hyprland (uwsm or not) is unaffected —
`hyprpolkitagent`, also Qt6, starts fine in the same boot.

## Root cause (partial)

`journalctl` shows Plasma's own `kwin_wayland` compositor failing before any Plasma app can
connect:

```
kwin_vulkan: Device AMD Radeon RX 480 Graphics (RADV POLARIS10) misses required Vulkan extensions
kwin_vulkan: VK_EXT_image_drm_format_modifier
...
kwin_wayland_drm: atomic commit failed: Permission denied
```

"No Qt platform plugin" is a downstream symptom: there is no live Wayland socket for
Plasma's apps to connect to because kwin itself did not come up.

The `Permission denied` on the atomic commit looks like a DRM-master handoff conflict:
SDDM's greeter also runs its own `kwin_wayland` for the login screen, and the Plasma
session's `kwin_wayland` may be failing to acquire the GPU because the greeter's compositor
did not release it cleanly.

Not root-caused past this point. The fingerprint to start from is the two `kwin_*` lines
above.
