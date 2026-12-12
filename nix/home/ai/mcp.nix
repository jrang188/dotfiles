{ pkgs, ... }:
let
  inherit (pkgs) _1password-cli nodejs uv;
in
{
  programs.mcp = {
    enable = true;
    servers = {
      nixos = {
        command = "uvx";
        args = [ "mcp-nixos" ];
      };
      astro = {
        type = "remote";
        url = "https://mcp.docs.astro.build/mcp";
      };
      kubernetes = {
        command = "npx";
        args = [
          "-y"
          "kubernetes-mcp-server@latest"
        ];
      };
      opentofu = {
        type = "streamable-http";
        url = "https://mcp.opentofu.org/mcp";
      };
      grafana = {
        command = "${_1password-cli}/bin/op";
        args = [
          "run"
          "--"
          "${uv}/bin/uvx"
          "mcp-grafana"
        ];
        env = {
          GRAFANA_URL = "https://grafana.tail8255cc.ts.net";
          GRAFANA_SERVICE_ACCOUNT_TOKEN = "op://Development/grafana-mcp/credential";
        };
      };
      # Hosted Honcho memory server. It authenticates with a Bearer key on
      # every request, which `headers` cannot express (no 1Password support),
      # so it goes through the `mcp-remote` stdio bridge under `op run` — same
      # credential-injection shape as grafana. `\${HONCHO_API_KEY}` is a
      # literal placeholder for mcp-remote to expand from the env that
      # `op run` fills in; the key itself never reaches the store.
      honcho = {
        command = "${_1password-cli}/bin/op";
        args = [
          "run"
          "--"
          "${nodejs}/bin/npx"
          "-y"
          "mcp-remote"
          "https://mcp.honcho.dev"
          "--header"
          "Authorization:Bearer \${HONCHO_API_KEY}"
          "--header"
          "X-Honcho-Workspace-ID:hermes"
          # Fixed-header auth: a 401 should fail loudly instead of kicking
          # off an OAuth browser sign-in.
          "--no-oauth"
        ];
        env.HONCHO_API_KEY = "op://Development/honcho/credential";
      };
    };
  };
}
