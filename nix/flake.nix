{
  description = "My Nix System Configurations";

  inputs = {
    # Main nixpkgs for NixOS (requires NixOS tests)
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Darwin-specific nixpkgs (faster, no NixOS tests required).
    #
    # The 2026-11-21 pin to 5b0748384e (swift-collections header padding on
    # Darwin) was dropped on 2026-12-04: nixpkgs-unstable contains that fix and
    # had rolled over to 27.05, which unstable nix-darwin (also 27.05) requires
    # via eval-config.nix's release check.
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    mac-app-util = {
      url = "github:hraban/mac-app-util";
      # Follow Darwin nixpkgs (the SBCL 2.6.0 build failure was
      # closed as cannot-repro; the pin was removed 2026-07).
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Home Manager for Darwin uses Darwin-specific nixpkgs
    home-manager-darwin = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    zen-browser.url = "github:0xc000022070/zen-browser-flake";

    lanzaboote = {
      # v1.2.0 (2026-09-26) over v1.1.0: its rust-overlay pin (1fb104a) uses
      # `stdenv.hostPlatform.is*` where 8534567 still used the deprecated
      # `stdenv.isLinux`/`isDarwin`, which was the last source of Lix's
      # `stdenv.is… is deprecated` warnings on kirby. The 1.2.0 Measured Boot
      # changes (PCR4 locking, 8→4 generations) only affect
      # `boot.lanzaboote.measuredBoot`, which kirby does not enable.
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    llm-agents.url = "github:numtide/llm-agents.nix";

    # Upstream's own nixpkgs pin, used only by hermes-agent below. Our nixpkgs
    # ships patchelf 0.15.2, and upstream's pm-packages.nix unconditionally
    # applies its patchelf 0.19.2 fixup patch (fails to apply to 0.15.2). This
    # revision has patchelf 0.19.2, so the desktop build succeeds there.
    nixpkgs-hermes.url = "github:NixOS/nixpkgs/02c087f3fe673c9e317f206a627cb6b910336dbe";

    # Nix/NixOS packaging is Tier 2 upstream (best-effort; main may break),
    # so pin to a tagged release rather than following main.
    hermes-agent = {
      url = "github:NousResearch/hermes-agent/v1.0.8";
      inputs.nixpkgs.follows = "nixpkgs-hermes";
      inputs.home-manager.follows = "home-manager";
    };

    # HEX local-first voice dictation. Linux-only (x86_64-/aarch64-linux), so
    # only kirby consumes it. Its nixpkgs must follow kirby's: upstream warns
    # that a Hex built against its own older pin can link an older glibc than
    # the graphics drivers need, find no Vulkan adapter and never open a
    # window (see upstream docs/nix.md).
    hex = {
      url = "github:anomalyco/hex";
      inputs.nixpkgs.follows = "nixpkgs";
      # Hex declares a home-manager input but never references it in its
      # outputs; follow ours so the lock file carries no second Home Manager.
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs =
    inputs:
    let
      # Common variables
      username = "sirwayne";
      darwinSystem = "aarch64-darwin";
      nixosSystem = "x86_64-linux";

      # Helper function to create specialArgs.
      #
      # NOTE: this spreads every flake input as a module argument by name, so any
      # module can reach `zen-browser`, `llm-agents`, `home-manager`, … without
      # going through an `extraArgs` parameter. Keep host-specific wiring to
      # inputs the host actually evaluates.
      mkSpecialArgs = { hostname }: inputs // { inherit username hostname inputs; };

      # Helper function to create home-manager configuration
      mkHomeManagerConfig =
        {
          hostname,
          homeImports,
        }:
        {
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            extraSpecialArgs = mkSpecialArgs { inherit hostname; };
            # Rename clobbered paths to <name>.backup instead of failing,
            # so home-manager can replace a previously-managed file with a
            # directory (or vice versa) without manual intervention.
            backupFileExtension = "backup";
            users.${username} = {
              imports = homeImports;
            };
          };
        };

      # Helper function to create system configurations
      mkSystem =
        {
          hostname,
          system,
          modules,
          homeImports,
        }:
        inputs.nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = mkSpecialArgs { inherit hostname; };
          modules = modules ++ [
            inputs.home-manager.nixosModules.home-manager
            (mkHomeManagerConfig {
              inherit hostname homeImports;
            })
          ];
        };

      # Helper function to create Darwin configurations
      mkDarwin =
        {
          hostname,
          modules,
          homeImports,
        }:
        inputs.darwin.lib.darwinSystem {
          system = darwinSystem;
          specialArgs = mkSpecialArgs { inherit hostname; };
          modules = modules ++ [
            inputs.mac-app-util.darwinModules.default
            inputs.home-manager-darwin.darwinModules.home-manager
            (mkHomeManagerConfig {
              inherit hostname homeImports;
            })
            inputs.nix-homebrew.darwinModules.nix-homebrew
            {
              nix-homebrew = {
                # Install Homebrew under the default prefix
                enable = true;

                # Apple Silicon Only: Also install Homebrew under the default Intel prefix for Rosetta 2
                enableRosetta = true;

                # User owning the Homebrew prefix
                user = username;

                # Automatically migrate existing Homebrew installations
                autoMigrate = true;
              };
            }
          ];
        };

      # `nix flake check` quality gates.
      #
      # Every check copies the whole flake source into the store first, so the
      # tools walk exactly what CI would see (`./.` is git-filtered, so this is
      # the same tree a fresh checkout has — including `pkgs/`, which nothing
      # else in the flake evaluates). A finding makes the derivation fail.
      mkChecks =
        pkgs:
        let
          src = ./.;

          # Run `script` over a writable copy of the source tree.
          check =
            name: tools: script:
            pkgs.runCommandLocal "check-${name}" { nativeBuildInputs = tools; } ''
              cp -r ${src} source
              chmod -R u+w source
              cd source
              ${script}
              touch $out
            '';
        in
        {
          # Fails if `nix fmt` (nixfmt-tree) would rewrite anything.
          #
          # Deliberately calls nixfmt over an explicit file list instead of
          # running `treefmt --ci`: the nixfmt-tree wrapper pins a
          # `--config-file` in the store, and in this sandbox treefmt resolved
          # its tree root to /nix/store itself — it walked 2.1M files and then
          # died trying to write temp files into read-only store paths. The
          # formatter is still nixfmt, so the result is identical.
          formatting = check "formatting" [ pkgs.nixfmt ] ''
            find . -name '*.nix' -print0 | xargs -0 nixfmt --check
          '';

          # statix lints every Nix file in the tree.
          statix = check "statix" [ pkgs.statix ] ''
            statix check .
          '';

          # deadnix fails on dead code and unused lambda arguments.
          deadnix = check "deadnix" [ pkgs.deadnix ] ''
            deadnix --fail .
          '';

          # Build the custom package so its FOD hashes are verified: no host
          # configuration evaluates it (`home/neovim.nix` only reaches it via
          # `pkgs.callPackage`, which `flake check` never walks into).
          unocss-language-server = pkgs.callPackage ./pkgs/unocss-language-server.nix { };
        };
    in
    {
      # Darwin configuration
      darwinConfigurations."Sterling-MBP" = mkDarwin {
        hostname = "Sterling-MBP";
        modules = [ ./hosts/darwin/Sterling-MBP ];
        homeImports = [
          ./home
          ./home/darwin
          inputs.mac-app-util.homeManagerModules.default
        ];
      };

      # NixOS configuration with secure boot
      nixosConfigurations."kirby" = mkSystem {
        hostname = "kirby-machine";
        system = nixosSystem;
        modules = [
          ./hosts/nixos/kirby
          inputs.lanzaboote.nixosModules.lanzaboote
        ];
        homeImports = [
          ./home
          ./home/nixos/kirby
          inputs.hermes-agent.homeManagerModules.default
        ];
      };

      checks = {
        ${darwinSystem} = mkChecks inputs.nixpkgs-darwin.legacyPackages.${darwinSystem};
        ${nixosSystem} = mkChecks inputs.nixpkgs.legacyPackages.${nixosSystem};
      };

      formatter = {
        ${darwinSystem} = inputs.nixpkgs-darwin.legacyPackages.${darwinSystem}.nixfmt-tree;
        ${nixosSystem} = inputs.nixpkgs.legacyPackages.${nixosSystem}.nixfmt-tree;
      };
    };
}
