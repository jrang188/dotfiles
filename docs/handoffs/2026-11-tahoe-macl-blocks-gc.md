# macOS Tahoe (26.x): `com.apple.macl` blocks `nix-collect-garbage`

**Status:** permanent platform behaviour on macOS 26.x; worked around in the `just clean` recipe.
**Dates:** observed from 2026-11 onward.

## Root cause

When Ghostty (or any GUI app launched from `/nix/store/...`) runs, macOS stamps the
`com.apple.macl` extended attribute on every file inside the `.app` bundle. On macOS 26.x
(Tahoe) this xattr is **TCC-protected** — not even root can strip it with `xattr -d`
(confirmed: all nested files return `EPERM`).

`nix-collect-garbage` calls `chmod -R +w` on stale store paths before deleting them. The
chmod hits EPERM on every macl'd file, and the entire GC aborts with
`0 store paths deleted`.

## What does not work

The old workaround, `sudo xattr -dr com.apple.macl …`, is **permanently broken on Tahoe**.
Do not re-add it, and do not attempt any other `xattr` variant — blocked by TCC.

## The workaround that ships (`just clean`)

The recipe takes a pre-clean step before GC:

1. take the dead-path list from `nix-store --gc --print-dead`
2. find every `.app` bundle in the store
3. `sudo rm -rf` the **whole dead store path** for each one that is on that list

Root can unlink entries from `/nix/store` without chmod'ing the files: unlink only needs
write permission on the parent directory, not on the file, which sidesteps the SACL
entirely.

**Liveness comes from nix, not from referrer counts.** An earlier heuristic used
`nix-store --query --referrers`, which was wrong in both directions: a path can have
referrers yet still be garbage (its referrer is itself garbage), and referrer data proved
unstable between runs. It also removed only the `.app` subdirectory, leaving a
_half-deleted store path_ behind (seen 2026-11-14: `ghostty-bin-1.3.1` persisted with an
empty `Applications/`). Whole-path removal on a `--print-dead` verdict fixes both.

If any `rm -rf` fails, the recipe aborts with a clear error **before** running GC, instead
of letting `nix-collect-garbage` fail on the chmod.

## Recurrence

Every `just darwin` cycle produces a new `ghostty-bin` hash. Once it becomes stale and has
been launched, it retains macl and blocks GC. The pre-clean step handles this automatically
on every `just clean`.

## Fingerprints

- `chmod '…': Operation not permitted` during GC → run `just clean` again; a path that is
  already half-deleted (empty `Applications/`) carries no `.app`, so the prune skips it and
  plain GC removes it normally.
- Do **not** mask GC failures with `2>/dev/null || true` — the root cause is deterministic,
  not transient.
