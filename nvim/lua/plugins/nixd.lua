local flake_path = vim.fn.expand("~/dotfiles/nix")
local hostname = (vim.loop.os_gethostname() or ""):gsub("%..*$", "")
local username = vim.env.USER or "sirwayne"
local is_darwin = (vim.loop.os_uname().sysname or "") == "Darwin"

-- The flake attribute is not always the machine's hostname: the NixOS host
-- reports `kirby-machine` at runtime while its flake output is `kirby`.
local flake_host = ({ ["kirby-machine"] = "kirby" })[hostname] or hostname
local configs_attr = is_darwin and "darwinConfigurations" or "nixosConfigurations"

local system_options_expr = string.format(
  [[
let
  flake = builtins.getFlake "%s";
in
  flake.%s."%s".options
]],
  flake_path,
  configs_attr,
  flake_host
)

-- Home Manager options are not exposed as `.config.home-manager.users.<name>.options`
-- (the user attr is a `types.attrsOf (submodule ...)`, so it evaluates to the bare
-- config). `getSubOptions` on the option type is the supported way to reach the
-- option tree, which is what nixd needs for `programs.*` completion inside home/.
local home_options_expr = string.format(
  [[
let
  flake = builtins.getFlake "%s";
in
  flake.%s."%s".options.home-manager.users.type.getSubOptions [
    "home-manager"
    "users"
    "%s"
  ]
]],
  flake_path,
  configs_attr,
  flake_host,
  username
)

return {
  "neovim/nvim-lspconfig",
  opts = {
    servers = {
      nixd = {
        settings = {
          nixd = {
            formatting = {
              command = { "nixfmt" },
            },
            nixpkgs = {
              expr = "import <nixpkgs> {}",
            },
            options = {
              system = {
                expr = system_options_expr,
              },
              home_manager = {
                expr = home_options_expr,
              },
            },
          },
        },
      },
    },
  },
}
