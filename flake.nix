{
  description = "A very basic flake";

  inputs = rec {
    nixpkgs-unstable .url = "github:NixOS/nixpkgs/nixos-unstable"     ;
    nixpkgs-stable   .url = "github:NixOS/nixpkgs/nixos-26.11";

    nixpkgs = nixpkgs-stable;

    k                  .url = "github:runtimeverification/k"             ;
    darwin             .url = "github:LnL7/nix-darwin"                   ;
    nix-cachyos-kernel .url = "github:xddxdd/nix-cachyos-kernel/release" ;
    mikan              .url = "git+https://codeberg.org/1lab/mikan?rev=2f7dce157928563a52632be23765ae28776c5afe";
    smi-usb-display    .url = "github:CyberKatze/smi-usb-display-nix"    ; # AI generated trash for my monitors to work on linux
    #agda-unimath       .url = "github:UniMath/agda-unimath/"             ;

    brian-i3-config = { url = "github:Brian-ED/brian-i3-config"; flake = false; };
    singeli         = { url = "github:mlochbaum/Singeli"       ; flake = false; };
    rocq-monae      = { url = "github:affeldt-aist/monae"      ; flake = false; };

    nixos-conf-editor = { url = "github:snowfallorg/nixos-conf-editor"           ; inputs.nixpkgs.follows = "nixpkgs"; };
    home-manager      = { url = "github:nix-community/home-manager/release-26.11"; inputs.nixpkgs.follows = "nixpkgs"; };
    stylix            = { url = "github:nix-community/stylix/release-26.11"      ; inputs.nixpkgs.follows = "nixpkgs"; };
    nixGL             = { url = "github:nix-community/nixGL"                     ; inputs.nixpkgs.follows = "nixpkgs"; };
    nix-watch         = { url = "github:Cloud-Scythe-Labs/nix-watch"             ; inputs.nixpkgs.follows = "nixpkgs"; };
    nvf               = { url = "github:notashelf/nvf"                           ; inputs.nixpkgs.follows = "nixpkgs"; };
    fenix             = { url = "github:nix-community/fenix"                     ; inputs.nixpkgs.follows = "nixpkgs"; };

    # Boomer is a zoom tool made by tsoding. This is a fork of it including a flake.nix
    boomer = {
      url = "github:nilp0inter/boomer?rev=3c1917956ac40de94a86d471202c968e4a93c3dd";
      inputs.nixpkgs.follows = "nixpkgs";
    };

  };

  outputs = inputs: let
    system = "x86_64-linux";
    win = "/mnt/windows";
    winUser = "${win}/Users/brian";
    env = {
      inherit system;
      config = {
        dyalog.acceptLicense = true;
        allowUnfreePackages = [
          "dyalog" "obsidian" "discord" "discord-unwrapped" "steam-unwrapped" "steam" "spotify"
          "vscode-extension-mark-wiemer-vscode-autohotkey-plus-plus" # Most of this one is MIT, it's just one asset that's not explicitly
          "factorio-space-age" # Game
          "terraform" # P5 project: I accept the terms in bsl11 license that I cannot use this package for commercial purposes. I infact use it for uni working with Odini, which is a company dedicated to research and is funded by donations.
          #"todool" # Nice todo app https://mktwsk.com/todool/ (or atleast it would be if it respected my home directory)
        ];
      };
      overlays = [
        inputs.nixGL.overlay
      ];
    };
    pkgs-unstable = import inputs.nixpkgs-unstable env;
    pkgs-stable   = import inputs.nixpkgs-stable   env;
    pkgs          = import inputs.nixpkgs          env;
    nixpkgs = inputs.nixpkgs;

    flakes = pkgs.lib.filterAttrs (_: input: pkgs.lib.isType "flake" input) inputs;
    nixPath = pkgs.lib.mapAttrsToList (n: _: "${n}=flake:${n}") flakes; # For disabling channels

    hostName = "brians-laptop";

    sojuConfigFile = pkgs.writeText "soju.conf" (''
      ${pkgs.lib.concatMapStringsSep "\n" (l: "listen ${l}") [
        "irc://localhost:6667"
      ]}
      hostname ${hostName}.localhost
    ''
    #+ ("tls ${tlsCertificate} ${tlsCertificateKey}") # Path to server TLS certificate. Example: tlsCertificate = "/var/host.cert"
    + ''
      message-store db
      http-origin${"" # takes a space-seperated list infront according to the nix options code
      }
      accept-proxy-ip${"" # takes a space-seperated list infront according to the nix options code
      }
    '');

    substituters = [
      "https://cache.nixos.org/"
      "https://mikan.cachix.org/"
      "https://coq-community.cachix.org"
      "https://coq.cachix.org"
      "https://math-comp.cachix.org"
      "https://k-framework.cachix.org"
    ];
    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "mikan.cachix.org-1:l1i58iAKFlQr1VcWPaYXExVYoVVPx8vXs+jfEttRFhA="
      "coq-community.cachix.org-1:WBDHojv8FM6nI4ZMh43X+2g6j4WpAn+dFhjhWmLCgnA="
      "coq.cachix.org-1:5QW/wwEnD+l2jvN6QRbRRsa4hBHG3QiQQ26cxu1F5tI="
      "math-comp.cachix.org-1:ZoAy3dSWncrBPpEsNHa1Rbio0Oly3TFrZXlVTdofbQU="
      "k-framework.cachix.org-1:jeyMXB2h28gpNRjuVkehg+zLj62ma1RnyyopA/20yFE="
    ];

  in {
    homeConfigurations.brian = inputs.home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = (import ./home.nix) ++ [
        inputs.stylix.homeModules.stylix
        ./pkgs/restic-temp.nix
      ];
      extraSpecialArgs = {inherit inputs system pkgs-stable pkgs-unstable winUser nixPath sojuConfigFile substituters; };
    };

    nixosConfigurations = {
      brians-laptop = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {inherit inputs pkgs-unstable win nixPath sojuConfigFile hostName substituters trusted-public-keys;};
        modules = (import ./configuration.nix) ++ [
          ./hardware/lenovo-C940-14IIL.nix
          ./unsafe-config.nix
          ./modules/cachyos-kernel.nix
          inputs.smi-usb-display.nixosModules.default
        ] ++ (if false then [ ./optional/vm.nix ] else []) ;
      };
      lifebook = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {inherit inputs nixPath;};
        modules = [
          ./hardware/lifebook-AH512.nix
          ./configuration.nix
          ./unsafe-config.nix
        ];
      };
      remote-server = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {inherit inputs nixPath;};
        modules = [
          ./hardware/qemu.nix
          ./qemu-config.nix
        ];
      };
    };

    darwinConfigurations.macOSIntel = inputs.darwin.lib.darwinSystem {
      system = "x86_64-darwin"; # I can generalize this when/if i get a non-intel mac
      specialArgs = {inherit inputs nixPath;};
      modules = [
        ./hardware/intel-mac.nix
        ./configuration-darwin.nix
        ./unsafe-config.nix
      ];
    };
  };
}
