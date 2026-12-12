{ config, ... }:
{
  # KDE Plasma autostart applications. Inactive on kirby today because Hyprland
  # is always enabled (and starts 1Password itself); kept as a fallback for the
  # Plasma session.
  xdg.configFile."autostart/1password.desktop" = {
    enable = !config.wayland.windowManager.hyprland.enable;
    text = ''
      [Desktop Entry]
      Type=Application
      Name=1Password
      Exec=1password --silent
      Icon=1password
      Terminal=false
      Categories=Utility;Security;
      X-GNOME-Autostart-enabled=true
    '';
  };
}
