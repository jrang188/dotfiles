_: {
  # package, portalPackage and xwayland.enable are all left at their module
  # defaults (pkgs.hyprland, pkgs.xdg-desktop-portal-hyprland, true). Only
  # withUWSM differs from the default.
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };
}
