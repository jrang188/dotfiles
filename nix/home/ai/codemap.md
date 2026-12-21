# nix/home/ai/

## Responsibility

Home Manager configuration for AI/agent tooling — `claude-code`, `opencode` (CLI + desktop app), `codex` (CLI + ChatGPT desktop), `antigravity-cli`, and the MCP (Model Context Protocol) server registry. Installs and configures AI coding assistants and their integration points (MCP servers, remote APIs) for all hosts.

## Design

- **Module aggregation via `default.nix`**: The directory is imported as `./ai` from `nix/home/default.nix`. Its `default.nix` re-exports five child modules: `claude-code.nix`, `mcp.nix`, `opencode.nix`, `codex.nix`, and `antigravity.nix`.
- **Package source vs. option provider**: `claude-code.nix`, `opencode.nix`, and `codex.nix` source their packages from `inputs.llm-agents` (`github:numtide/llm-agents.nix`); `antigravity.nix` uses the default nixpkgs package. The `programs.*` options themselves come from the `home-manager` input — `llm-agents` ships packages only, no Home Manager modules. `llm-agents` is injected via `extraArgs` (→ `mkSpecialArgs` → `extraSpecialArgs`) from `flake.nix`.
- **Single source of truth for MCP servers**: `mcp.nix` defines the server registry once in `programs.mcp.servers`. `claude-code.nix`, `opencode.nix`, and `antigravity.nix` all set `enableMcpIntegration = true` to consume it, so adding/removing a server requires editing only `mcp.nix`.
- **opencode config is Nix-managed**: `opencode.nix` sets `programs.opencode.settings` (written to `~/.config/opencode/opencode.json`) and `xdg.configFile."opencode/cli.json"` (OpenCode v2 terminal settings at `~/.config/opencode/cli.json`), both at build time. These paths are gitignored in `opencode/.gitignore`, ignored by `.stowrc`, and no longer edited by hand. The `cli.json` entry carries `force = true` because v2's `serve --service` rewrites that file at runtime; without it, HM's `checkLinkTargets` aborts activation on the second backup (`Existing file '…/cli.json.backup' would be clobbered`). OpenCode's Honcho memory integration is the `@honcho-ai/opencode-honcho` plugin declared in `plugins`; its runtime config/secrets live in plugin-owned `~/.honcho/config.json` (written by `/honcho:setup`), not Nix. The generic Honcho MCP server was removed from `mcp.nix` so OpenCode doesn't expose duplicate `honcho_*` tools.
- **Flat, no submodules**: each file is a standalone module with no shared helpers; everything is applied unconditionally on every host. OpenCode 2 desktop is installed on both Darwin and Linux (upstream `llm-agents` provides builds for both).

## Flow

1. `nix/home/default.nix` imports `./ai`.
2. `./ai/default.nix` delegates to `./claude-code.nix`, `./mcp.nix`, `./opencode.nix`, `./codex.nix`, and `./antigravity.nix`.
3. `claude-code.nix` sets `programs.claude-code.enable = true`, using the package from `inputs.llm-agents.packages.${system}.claude-code`, enables MCP integration, and adds `pkgs.claude-agent-acp` to `home.packages`.
4. `opencode.nix` sets `programs.opencode.enable = true`, wrapping the `inputs.llm-agents.packages.${system}.opencode2` package (OpenCode v2) in a `symlinkJoin` that aliases `bin/opencode2` → `bin/opencode`, enables MCP integration, and declares native v2 settings (`model = "opencode-go/deepseek-v4.1-flash"`, `plugins = [ "oh-my-opencode-slim" "@honcho-ai/opencode-honcho" ]`, `agents.{explore,general}.disabled`, `experimental.subagent_depth = 2`) plus the terminal theme via the Nix-managed `~/.config/opencode/cli.json` (`theme.name = "tokyonight"`). adds `…opencode2-desktop` (installs as "OpenCode 2.app" on Darwin; on Linux ships the `opencode2-desktop` binary and "OpenCode 2" desktop entry; version-locked to the same CLI) to `home.packages` on all hosts; kirby binds it to `ALT + O` in `home/nixos/kirby/hyprland.nix`.
5. `codex.nix` adds `inputs.llm-agents.packages.${system}.codex` (CLI) and `…chatgpt` to `home.packages` on **all** hosts. "Codex desktop" is the ChatGPT desktop app, since Codex became a mode inside it in 2026-07 and there is no separate Codex installer. Config/auth stay in `~/.codex`, outside Nix.
6. `antigravity.nix` enables `programs.antigravity-cli` (default nixpkgs package) with MCP integration.
7. `mcp.nix` sets `programs.mcp.enable = true` and registers five servers (the single source of truth for all three consumers):
   - **nixos** — local via `uvx mcp-nixos`
   - **astro** — remote at `https://mcp.docs.astro.build/mcp`
   - **kubernetes** — local via `npx kubernetes-mcp-server@latest`
   - **opentofu** — remote streamable-http at `https://mcp.opentofu.org/mcp`
   - **grafana** — local via 1Password-injected `uvx mcp-grafana` against `grafana.tail8255cc.ts.net`

   Honcho is no longer an MCP server: OpenCode gets automatic memory through the `@honcho-ai/opencode-honcho` plugin (configured at runtime in `~/.honcho/config.json`).

## Integration

- **Parent**: `nix/home/default.nix` (imported as `./ai`).
- **Dependency**: `inputs.llm-agents` from `nix/flake.nix` line 44, passed via `extraArgs` (line 194) → `extraSpecialArgs`.
- **Consumers**: The `programs.claude-code`, `programs.opencode`, `programs.antigravity-cli`, and `programs.mcp` Home Manager options, provided by the `home-manager` input (not `llm-agents`).
- **MCP integration**: `programs.mcp.servers` feeds `programs.claude-code.mcpServers`, `programs.opencode.settings.mcp`, and `programs.antigravity-cli.mcpServers` via `enableMcpIntegration` on each.
- **MCP servers depend on**: `uvx` (from `uv` package in common packages), `npx` (from `nodejs` in common packages), `_1password-cli` (for grafana credential injection), and network access for remote servers.
