_: {
  imports = [
    ./system.nix
    ./security.nix
  ];

  # Only `gc` runs on a schedule here. `nix.optimise.automatic` is left at its
  # default (false) because `nix.settings.auto-optimise-store` already dedupes
  # on the fly, so a weekly `nix-store --optimise` would add nothing; setting
  # `optimise.interval` alone is inert (it is only read when `automatic` is on).
  nix.gc.interval = {
    Weekday = 0;
    Hour = 3;
    Minute = 0;
  };
}
