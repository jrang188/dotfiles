# kirby: uwsm Hyprland login loop

**Status:** RESOLVED 2026-08-29 — the fix is one line and must stay.
**Invariant:** `wayland.windowManager.hyprland.systemd.enable = false` in
`nix/home/nixos/kirby/hyprland.nix`.

## Symptom

Selecting "Hyprland (uwsm-managed)" at SDDM appeared to log in, then immediately returned to
the greeter. The plain `hyprland.desktop` session worked fine. No error surfaced anywhere: no
crash, no coredump, exit code 0.

## Why it was hard to spot

In the journal the compositor unit looks _successful_:

```
wayland-wm@hyprland.desktop.service: Consumed ~800ms CPU time over ~1.0s wall clock time
wayland-wm@hyprland.desktop.service: Triggering OnSuccess= dependencies.
```

Hyprland's own detailed log goes to `/run/user/1000/hypr/<instance>/hyprland.log`, which is
**deleted when the instance exits**, so the actual reason is gone by the time you look. The
`~1.0s` runtime plus `OnSuccess=` is the fingerprint.

## Root cause

Home Manager's `wayland.windowManager.hyprland.systemd.enable` defaults to **true**, which
injects into `hyprland.conf`:

```
exec-once = ... && systemctl --user stop hyprland-session.target && systemctl --user start hyprland-session.target
```

`hyprland-session.target` has `PropagatesStopTo=graphical-session.target`. Under uwsm the
compositor is chained to that target (`wayland-session@hyprland.desktop.target`
`BindsTo=graphical-session.target`; `wayland-wm@hyprland.desktop.service`
`BindsTo=wayland-session@...`), so the momentary `stop` propagates _back into the
compositor's own unit_ and SIGTERMs Hyprland about a second after a fully successful start.

Upstream report: <https://github.com/hyprwm/Hyprland/issues/15688>.

## Fix and trade-off

`systemd.enable = false`. uwsm brings up `graphical-session.target` itself, so nothing is lost
under uwsm. It is **not** redundant — the default is `true`.

Trade-off: the plain (non-uwsm) `hyprland.desktop` session no longer starts
`graphical-session.target`, so `hypridle` / `hyprpaper` / `hyprsunset` / `swaync` (all
`WantedBy=graphical-session.target`) will not autostart there. Log in via
"Hyprland (uwsm-managed)".

## It is a race, and it was latent for months

The hook fires from the compositor's own `exec-once` chain:
`dbus-update-activation-environment` exports `WAYLAND_DISPLAY` (which releases uwsm's
`wayland-session-waitenv.service` and lets uwsm begin activating `graphical-session.target`),
and the very next command in the same `&&` chain is the `systemctl --user stop`. If the stop
job lands before `graphical-session.target` activates, it is a no-op and the session lives;
if activation wins, the stop cascades and kills the compositor.

Journal proof from 2026-08-29: **the same generation 143 closure survived 1h38m at 20:52 and
died in 1.0s at 22:35 the same evening** (and had survived 22min and 6h sessions on
Jul 26–27). The win/loss is visible in the user-session target order: winners log
`Reached target Current graphical user session` → `Reached target Hyprland compositor
session` with no stops; losers log `Reached target Startup of XDG autostart applications`
immediately followed by `Stopped target ...` cascading down. gen143's generated config (still
in the nix store, `home-manager-files/.config/hypr/hyprland.conf` line 1) contains the
identical hook, confirming no config change caused the flip. Why the race bias flipped on
Aug 29 was never identified (ruled out: uwsm 0.26.6→0.26.7 is cosmetic, systemd/HM identical
across win+loss on the same closure, NTP clock-jump timing does not correlate).

## It was documented online all along

The [NixOS Wiki Hyprland page](https://wiki.nixos.org/wiki/Hyprland) carries an explicit
warning — "If you use the Home Manager module, make sure to disable systemd integration, as
it conflicts with UWSM" — with the exact `systemd.enable = false` fix, plus
[hyprwm/Hyprland#15688](https://github.com/hyprwm/Hyprland/issues/15688) (Aug 2026, with a
comment diagnosing the identical home-manager mechanism). Home Manager's own docs do NOT
mention uwsm (repo searched, zero hits), so the wiki is the discoverable source.

This reproduced identically on Hyprland 0.56.0 and 0.56.2, with and without hy3, and on both
the old and new nixpkgs — because it is a home-manager config issue.

## Unrelated concurrent regression

The Qt6 "no Qt platform plugin could be initialized" errors seen in the same journals were a
real _concurrent_ nixpkgs regression (it broke `hyprpolkitagent` and Plasma), but it was never
what caused the uwsm loop; that regression is gone as of nixpkgs `83199d0` (0 occurrences).
