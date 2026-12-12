{ username, ... }:
{
  # import sub modules
  imports = [
    ./zsh.nix
    ./neovim.nix
    ./yazi.nix
    ./git.nix
    ./oh-my-posh.nix
    ./packages.nix
    ./ai
    ./tmux.nix
  ];

  # Home Manager needs a bit of information about you and the
  # paths it should manage.
  home = {
    inherit username;

    # `homeDirectory` is deliberately not set: Home Manager derives it from
    # `users.users.<name>.home` when it runs as a system module (both the NixOS
    # and nix-darwin paths import `modules/nixos/common.nix`), so a hand-written
    # /Users-vs-/home guess would only drift from the real value.

    # This value determines the Home Manager release that your
    # configuration is compatible with. This helps avoid breakage
    # when a new Home Manager release introduces backwards
    # incompatible changes.
    #
    # You can update Home Manager without changing this value. See
    # the Home Manager release notes for a list of state version
    # changes in each release.
    stateVersion = "24.11";
  };

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;

  # Experiment NH
  programs.nh = {
    enable = true;
    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep-since 30d --keep 10 --optimise";
    };
  };
}
