_: {
  # Needed on NixOS when running non-Nix toolchains that ship prebuilt
  # binaries (e.g. FNM, possibly UV).
  programs.nix-ld.enable = true;
}
