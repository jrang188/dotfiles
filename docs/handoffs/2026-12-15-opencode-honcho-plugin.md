# OpenCode: switch Honcho from MCP server to the official plugin

**Status:** Nix edits applied in the working tree (`nix/home/ai/opencode.nix`,
`nix/home/ai/mcp.nix`, codemaps, `AGENTS.md`), not yet rebuilt/applied. The
plugin still needs an interactive `/honcho:setup` inside OpenCode.

## Context

OpenCode was not using Honcho proactively. Investigation on 2026-12-15 showed
the hand-rolled `honcho` MCP server (`mcp-remote` under `op run` in
`mcp.nix`) **was connected** (`opencode mcp list` → connected, 42 tools), but
MCP is pull-only: no prompt injection, no automatic message capture, and the
server instructions say to stay in recall mode unless asked. The only loaded
plugin was `oh-my-opencode-slim`, which has no Honcho integration.

Honcho documents a dedicated OpenCode plugin,
`@honcho-ai/opencode-honcho`:
<https://honcho.dev/docs/v3/guides/integrations/opencode>.

Its default behaviour is the proactive part we want:

- saves every user/assistant message to the session's Honcho session
- injects memory directives + the peer card into the system prompt once per
  session (OpenCode v2 hook `session.hook("context")`)
- installs a `honcho-memory` skill into `~/.config/opencode/skills/`
- exposes `honcho_chat`, `honcho_search`, `honcho_create_conclusion`, etc.

## Changes made

- `nix/home/ai/opencode.nix` — added `"@honcho-ai/opencode-honcho"` to
  `programs.opencode.settings.plugins` (next to `oh-my-opencode-slim`) with a
  comment explaining why auth/config lives outside Nix.
- `nix/home/ai/mcp.nix` — removed the `honcho` MCP server block and the now
  unused `nodejs` import (`_1password-cli` and `uv` remain for grafana).
  Keeping it would expose duplicate `honcho_*` tools next to the plugin's
  tools. **Side effect:** because `mcp.nix` is the shared registry, Honcho MCP
  is also gone from Claude Code and Antigravity. It was added only three days
  earlier and Claude Code had no visible Honcho usage; if one of those
  clients needs it later, add a client-specific entry rather than putting it
  back in the shared registry (otherwise OpenCode gets the duplicates again).
- `nix/home/ai/codemap.md`, `opencode/codemap.md`, `AGENTS.md` — updated the
  plugin list / MCP registry documentation and removed the stale Honcho MCP
  references.

## Why `~/.honcho/config.json` is not Nix-managed

The plugin writes its own config and secrets to `~/.honcho/config.json`
(keys `hosts.opencode.*`: `apiKey` / `oauth`, `peerName`, `workspace`,
`aiPeer`; it also keeps `opencode-honcho.log` and
`opencode-import-state.json` alongside). `/honcho:setup` also writes the
`honcho-memory` skill into `~/.config/opencode/skills/`. Making either a
read-only Home Manager symlink would break those runtime writes (same class
of issue as `cli.json`, which is why `cli.json` already carries
`force = true`). The Nix-managed part is only the `plugins` declaration.

## Remaining manual steps

1. Format/lint and apply the dotfiles changes:

   ```bash
   cd ~/dotfiles
   just format
   just lint
   just darwin
   ```

   (or `darwin-rebuild switch --flake ~/dotfiles/nix#Sterling-MBP`).

2. Verify the generated config now lists the plugin and no `honcho` MCP
   server:

   ```bash
   jq '.plugins, .mcp' ~/.config/opencode/opencode.json
   opencode mcp list   # honcho should be absent; other servers unaffected
   ```

3. In OpenCode, run `/honcho:setup` and sign in / provide the Honcho Cloud
   API key. The existing credential is in 1Password at
   `op://Development/honcho/credential`, or use the browser sign-in flow.
   (The old `op run` injection disappeared with the MCP server; the plugin
   stores the key in `~/.honcho/config.json` itself.)

4. Point the plugin at the same workspace as the Hermes agent:

   - `/honcho:config` → set `workspace` to `hermes` (the old MCP pinned
     `X-Honcho-Workspace-ID: hermes`).
   - Check `peerName` / `aiPeer` in `/honcho:settings`; defaults are `$USER`
     and `opencode`. Adjust `aiPeer` (e.g. to whatever the Hermes agent uses)
     if both should write as the same assistant peer.

5. Verify with `/honcho:status`. It should show the effective settings, auth
   method, Honcho session id, and scopes. Then check
   `~/.honcho/opencode-honcho.log` and confirm
   `~/.config/opencode/skills/honcho-memory/SKILL.md` exists.

6. Smoke test: start a fresh OpenCode session, send a message, and confirm in
   the plugin log (or Honcho dashboard) that the session/message was saved
   and that the system-prompt block was injected. `honcho_chat` /
   `honcho_search` should be available as plugin tools.

## Notes

- The old MCP setup also emitted benign `mcp-remote` protocol-probe warnings
  in `opencode.log` (`server-discover-probe-1 ... Unsupported protocol
  version: 2026-07-28`). Those disappear with the MCP server removal.
- `grafana` MCP has an unrelated existing failure
  (`duplicate "initialize" received`); not touched here.
- Verification performed in this session (2026-12-15): `just format`
  (0 files changed), `just lint` (`statix check .` and `deadnix --fail .`
  passed), and `nix eval` on Sterling-MBP confirmed
  `programs.opencode.settings.plugins == ["oh-my-opencode-slim"
  "@honcho-ai/opencode-honcho"]` and `programs.mcp.servers` keys no longer
  contain `honcho`. The `just darwin` switch itself was not run — it and the
  interactive `/honcho:setup` steps above remain.
