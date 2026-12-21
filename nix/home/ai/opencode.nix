{
  inputs,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) system;

  # OpenCode v2 (npm @opencode/cli line). The llm-agents package only ships
  # bin/opencode2, while upstream exposes both `opencode` and `opencode2`
  # bin names — alias `opencode` so the standard command keeps working and
  # runs v2. v1 and v2 cannot be installed side by side anyway.
  opencode-v2 = inputs.llm-agents.packages.${system}.opencode2;

  # Desktop client, version-locked to the CLI above. On Darwin it installs as
  # "OpenCode 2.app" (coexists with a v1 install); on Linux it ships the
  # `opencode2-desktop` binary and an "OpenCode 2" desktop entry.
  opencode2-desktop = inputs.llm-agents.packages.${system}.opencode2-desktop;
in
{
  # Available on macOS and Linux.
  home.packages = [ opencode2-desktop ];

  programs.opencode = {
    enable = true;
    package = pkgs.symlinkJoin {
      name = "${opencode-v2.name}-aliased";
      inherit (opencode-v2) meta;
      paths = [ opencode-v2 ];
      postBuild = ''
        ln -s opencode2 $out/bin/opencode
      '';
    };
    enableMcpIntegration = true;
    # Native v2 config keys. Dropped `lsp = true` (v2 accepts the key but
    # runs no language servers, exposes no LSP tools, and produces no
    # diagnostics); flat v1 `mcp` from enableMcpIntegration still works.
    settings = {
      model = "opencode-go/deepseek-v4.1-flash";
      plugins = [
        "oh-my-opencode-slim"
        # Official Honcho memory integration. It replaces the generic Honcho
        # MCP server (removed from mcp.nix): the plugin auto-saves messages,
        # injects the peer card + memory directives into the system prompt,
        # and installs the honcho-memory skill. Settings/auth live in the
        # plugin-owned ~/.honcho/config.json (written by /honcho:setup), not
        # Nix, so the API key/OAuth token never enter the store.
        "@honcho-ai/opencode-honcho"
      ];
      agents = {
        explore = {
          disabled = true;
        };
        general = {
          disabled = true;
        };
      };
      # oh-my-opencode-slim: v2 hosts cap subagent nesting at 1 by default;
      # raise it so advisor subagents (explorer/oracle) can read images.
      experimental = {
        subagent_depth = 2;
      };
    };

    # v2 replaced v1's layered tui.json with one global cli.json. The module
    # injects `"$schema"` itself, so this replaces the hand-written JSON.
    cli.theme.name = "tokyonight";
  };

  # v2's `serve --service` process rewrites cli.json at runtime (replacing the
  # HM symlink with a regular file and dropping a service.json sibling). With
  # `backupFileExtension = "backup"` (flake.nix), HM would back it up on one
  # activation and then abort every later one with "Existing file
  # '…/cli.json.backup' would be clobbered", failing the home-manager unit.
  #
  # `force` has to sit on the `home.file` entry the module generates for
  # cli.json. `xdg.configFile` writes that same entry, so defining only `force`
  # here merges into the module's `source` rather than replacing it.
  xdg.configFile."opencode/cli.json".force = true;
}
