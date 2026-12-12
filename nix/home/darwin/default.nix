{ pkgs, ... }:
{
  imports = [
    ../../modules/home/gui.nix
    ./aerospace.nix
    ./packages.nix
    ./sketchybar.nix
  ];

  # Pre-built macOS app rather than the from-source Linux build.
  programs.ghostty.package = pkgs.ghostty-bin;

  programs.zsh.oh-my-zsh.plugins = [ "macos" ];
}
