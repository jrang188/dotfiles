_: {
  # Desktop environment and related services
  services = {
    # X11 is kept for SDDM and X11 apps; the Plasma 6 module does not enable it
    # on its own.
    xserver.enable = true;

    # Enable the KDE Plasma Desktop Environment.
    desktopManager.plasma6.enable = true;

    # Enable the SDDM display manager
    displayManager.sddm.enable = true;

    # Configure keymap in X11
    xserver.xkb = {
      layout = "us";
      variant = "";
    };

    # Enable CUPS to print documents.
    printing.enable = true;

    # Enable sound with pipewire.
    pulseaudio.enable = false;
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };

    # List services that you want to enable:

    # Enable the OpenSSH daemon.
    openssh.enable = true;
  };
  security.rtkit.enable = true;

  programs.coolercontrol.enable = true;
}
