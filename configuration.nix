[
  # Disable channels
  ({nixPath, ...}: {
    nix = {
      channel.enable = false;
      settings.nix-path = nixPath; # For disabling channels
    };
  })

({config, pkgs, pkgs-unstable, inputs, nixPath, sojuConfigFile, hostName, substituters, trusted-public-keys, ... }:
{
  nix = {
    inherit nixPath;
    # removing __functor for tack compatibility
    registry = pkgs.lib.mapAttrs (_: flake: {inherit flake;}) (removeAttrs inputs [ "__functor" ]);
    settings = {
      experimental-features = [ "nix-command" "flakes" "pipe-operators" ];
      warn-dirty = false;
      flake-registry = ""; # ensures flakes are truly self-contained, by disabling bad feature: https://nix.dev/manual/nix/2.34/command-ref/conf-file.html#conf-flake-registry
      inherit substituters trusted-public-keys;
    };
  };

  boot = {
    loader = {
      systemd-boot = {
        configurationLimit = 10; # Auto-deletes stuff in /boot. It keeps filling up
        enable = true;
      };
      efi.canTouchEfiVariables = true;
    };
    initrd.systemd.network.wait-online.enable = false; # Apparently improves boot time. Why should the boot process wait for internet?
    supportedFilesystems = [ "ntfs" "ext4" ];
    kernelParams = ["video=1024x768@60"];
  };

  networking = {
    inherit hostName;

    # wireless.enable = true;  # Enables wireless support via wpa_supplicant
    networkmanager.enable = true; # Enable networking
    networkmanager.unmanaged = ["interface-name:docker0" "interface-name:veth*"]; # Fixes docker for some reason. Without this, wifi doesn't connect

    # Configure network proxy if necessary
    # proxy.default = "http://user:password@proxy:port/";
    # proxy.noProxy = "127.0.0.1,localhost,internal.domain";

    firewall = {
      enable = true;

      # Open ports in the firewall
      allowedTCPPorts = [ 22 ];
      allowedUDPPorts = [];
    };
  };

  # Set your time zone
  time.timeZone = "Europe/Copenhagen";

  # Select internationalisation properties
  i18n.defaultLocale = "en_US.UTF-8";
  #i18n.defaultLocale = "fo_FO.UTF-8";

  powerManagement.powertop.enable = true; # powertop auto tuning on startup # Disabled usb after some time of incativity, so not usable on desktop

  services = {
    swapspace.enable = true; # Replaces swapDevices swapfile

    journald.extraConfig = "SystemMaxUse=1G"; # I would set 2G but it's lying, since my log size turned from 5G to 2.2G. Am compensating.

    pulseaudio.extraClientConf = "cookie-file = /tmp/pulse-cookie";

    blueman.enable = true;
    udisks2.enable = true; # For automounting usbs

    picom = {
      enable = true;
      package = pkgs.picom-pijulius;
      wintypes = { # Window types special rules
        popup_menu = { opacity = 1; };
        dropdown_menu = { opacity = 1; };
      };
      opacityRules = []; # ["95:class_g = 'URxvt' && !_NET_WM_STATE@:32a" "0:_NET_WM_STATE@:32a *= '_NET_WM_STATE_HIDDEN'"]
      menuOpacity = 1; # integer or floating point number between 0 and 1 (both inclusive)
      vSync = true;
      backend = "egl"; # one of "egl", "glx", "xrender", "xr_glx_hybrid" # I still had problems while running with xrender
    };


    # SMI Screen driver
    smi-usb-display = {
      enable = true;
      evdiDeviceCount = 2;
      package = pkgs.callPackage ./pkgs/SMI.nix {
        evdi = config.boot.kernelPackages.evdi;
      };
    };

    # Powermanagment
    tlp.enable = true; # TLP power management daemon
    upower.enable = true; # DBus service that provides power management support to applications.
    fail2ban.enable = true; # Security for ssh, ratelimiting and such
    libinput.enable = true; # Enable touchpad support (enabled default in most desktopManager)

    # Enable the OpenSSH daemon
    openssh = {
      enable = true;
      ports = [ 22 ];
      settings = {
        PasswordAuthentication = false; # Should probably be true
        PubkeyAuthentication = true;
        AllowUsers = null; # Allows all users by default. Can be [ "user1" "user2" ]
        UseDns = true;
        X11Forwarding = false;
        PermitRootLogin = "prohibit-password"; # "yes", "without-password", "prohibit-password", "forced-commands-only", "no"
      };
    };

    # Firefox settings (Haven't looked into it yet)
    # firefox-syncserver = {
    #   secrets = "./file.json";
    #   enable = true;
    #   singleNode.enable = true;
    # };

    displayManager.defaultSession = "none+i3";
    xserver = {
      excludePackages = [ pkgs.xterm ];
      videoDrivers = [ "modesetting" "fbdev" ];
      enable = true; # Enable the X11 windowing system
      displayManager = {
        sessionCommands = "${pkgs.xkbset}/bin/xkbset bouncekeys 50"; # 70 is too high, 40 is too low. Also TODO this doesn't consistently get applied, so need to activate it somewhere else.
        lightdm.extraConfig = ''
          smart-xsession-errors=true
        '';
      };

      windowManager.i3 = {
        enable = true;
        configFile = "${inputs.brian-i3-config}/config";
        extraPackages = [];
      };

      # Configure keymap in X11
      xkb = {
        options = "grp:lswitch";
        layout = "fo,bqn";
        variant = "";
      };
    };

    # Enable CUPS to print documents
    printing.enable = true;

    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      jack.enable = false; # Used for audio work, which I don't do
    };
    # Trying to handle multiple monitors, WIP
    #autorandr = {
    #  enable = true;
    #  profiles = {
    #    mobile = {
    #      fingerprint = {
    #        eDP-1 = "00ffffffffffff0030e41f0600000000001c0104a51f117802e085a3544e9b260e5054000000010101010101010101010101010101012e3680a070381f403020350035ae1000001a542b80a070381f403020350035ae1000001a000000fe004c4720446973706c61790a2020000000fe004c503134305746392d5350453200be";
    #      };
    #      config = {
    #        eDP-1.enable = true;
    #        eDP-1.primary = true;
    #      };
    #    };
    #    docked = {
    #      fingerprint = {
    #        eDP-1 = "00ffffffffffff0030e41f0600000000001c0104a51f117802e085a3544e9b260e5054000000010101010101010101010101010101012e3680a070381f403020350035ae1000001a542b80a070381f403020350035ae1000001a000000fe004c4720446973706c61790a2020000000fe004c503134305746392d5350453200be";
    #        HDMI-1 = "00ffffffffffff004c2d3e0f000e0001011c0103806f3e780a23ada4544d99260f474abdef80714f81c0810081809500a9c0b300010104740030f2705a80b0588a00501d7400001e023a801871382d40582c4500501d7400001e000000fd00184b0f511e000a202020202020000000fc0053414d53554e470a202020202001f702034cf0535f101f041305142021225d5e626364071603122909070715075057070183010000e2004fe30503016e030c001000b83c20008001020304e3060d01e50e60616566e5018b849001011d80d0721c1620102c2580501d7400009e662156aa51001e30468f3300501d7400001e000000000000000000000000000000a3";
    #      };
    #      config = {
    #        eDP-1.enable = true;
    #        HDMI-1.enable = true;
    #        HDMI-1.position = "1920x0";
    #      };
    #    };
    #  };
    #};

    #soju = {
    #  enable = true;
    #  configFile = sojuConfigFile;
    #};
  };

  # P5 project
  virtualisation.docker = { enable = true; package = pkgs-unstable.docker; };

  environment = {
    ## Apparently dyalogscript's /bin/dyalogscript is better than "/usr/bin/env dyalogscript".
    ## This enables it
    bindyalogscript = "${pkgs-unstable.dyalog}/bin/dyalogscript";

    # List packages installed in system profile. To search, run:
    # $ nix search wget
    systemPackages = with pkgs; [ # These are duplicates from home, TODO: Simplify the shared pkgs list
      xviewer           # Image viewer
      copyq             # clipboard saving
      xcolor            # color-pick shortcut for i3
      alacritty         # My chosen terminal. Loads quickly, and doesn't have a inbuilt-windowmanager to complicate it
      xdotool           # Useful for automating tasks
      rofi              # Used by i3 for fancy UI
      xev          # I use this for testing button presses on i3
      xbacklight   # Modify device brightness, xrandr can only modify software brightness
      gnome-clocks      # Needed a timer
      baobab            # Drive space tree-like view
      haruna            # Video player
      gh                # github commands
      libllvm           # Playing around with llvm IR
      pet               # Snippet manager, not exactly sure what that means
      lxappearance      # GTK theme switcher, useful for i3
      audacious         # For playing music
      firefox
      nemo
      xclip
      unzip
      xed-editor
      gnome-system-monitor
      pavucontrol        # Audio interface
      brightnessctl      # For i3 brightness without sudo
      llvmPackages.clangWithLibcAndBasicRtAndLibcxx llvmPackages.clang-manpages # Will remove later, temporary till I fix permission issues with using zig for building with make
      arc-theme          # Dark theme related: Arc-Dark GTK theme
      gnome-themes-extra # Dark theme related: Includes Adwaita-dark
      simplescreenrecorder # My favorite recording software
      (import ./pkgs/cbqn.nix pkgs) bqn386 # BQN interpreter and font
      git
    ] ++ [ # The rest is extra packages not found in home
      inputs.home-manager.packages.${pkgs.stdenv.hostPlatform.system}.home-manager
    ];
    sessionVariables = { LIBVA_DRIVER_NAME = "iHD"; }; # Optionally, set the environment variable
    pathsToLink = [ "/libexec" ]; # For i3
    etc = {
      "xdg/gtk-2.0/gtkrc".text = "gtk-error-bell=0";
      "xdg/gtk-3.0/settings.ini".text = ''
        [Settings]
        gtk-error-bell=false
      '';
      "xdg/gtk-4.0/settings.ini".text = ''
        [Settings]
        gtk-error-bell=false
      '';
    };
  };

  programs = {

    ssh = {
      knownHosts = {
        gitlab = {
          extraHostNames = [ "gitlab.com" "172.65.251.78" ];
          publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAfuCHKVTjquxvt6CM6tdG4SLp1Btn/nOeHHE5UOzRdf";
        };
      };
    };

    i3lock.enable = true;
    dconf.enable = true; # For i3

    # Some programs need SUID wrappers, can be configured further or are started in user sessions
    mtr.enable = true;
    gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };
  };

  users.users.brian = { # Define a user account. Don't forget to set a password with ‘passwd’
    isNormalUser = true;
    initialPassword = "ChangeThisASAP123";
    description = "Brian Ellingsgaard";
    openssh.authorizedKeys.keys = [
      #"ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQD..." # Replace with your actual public key
    ];
    extraGroups = [ "docker" "networkmanager" "wheel" "video" "www-data" ]; # Video added so that i3 can change brightness. # www-data is for Pelican # Docker for P5
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (pkgs.lib.getName pkg) [
    "smi-usb-display"
    "displaylink"
  ];

  nixpkgs.overlays = [

    # This overlay applies a pr fixing lightdm to use xdg standards
    (final: prev: {
      lightdm = prev.lightdm.overrideAttrs (old: {
        patches = (old.patches or []) ++ [
          (final.fetchpatch {
            url = "https://github.com/ubuntu/lightdm/pull/335.diff";
            hash = "sha256-tn5LOOZasT2MxNq1fTNjl3eVkQUe3g1WBkteoOz3W1Q=";
          })
        ];
      });
    })
  ];

  security = {
    # Turns on logging of /home/brian
    #auditd.enable = true;
    #audit = {
    #  enable = true;
    #  rules = [
    #    "-w /home/brian -p wa -k composewatch"
    #  ];
    #};
    rtkit.enable = true; # Enable sound with pipewire
    pam.loginLimits = [ { domain = "@users"; item = "rtprio"; type = "-"; value = 1; } ]; # Set system schedular's priority for @users. Apparently improved swayWM perf, found it in their docs
  };

  hardware = {
    graphics = {
      enable = true;
      extraPackages = with pkgs; [
        intel-media-driver # For Broadwell (2014) or newer processors. LIBVA_DRIVER_NAME=iHD
      ];
    };
    bluetooth = {
      enable = true;
      powerOnBoot = true;
    };
  };

  systemd = {

    # Disabled: systemd errors when starting sleeping and makes
    # my laptop freeze on systemd "boot" screen.
    targets = {
      sleep.enable = true;

      # Suspend to RAM.
      # Sets apps to be low power usage.
      suspend.enable = true;

      # Suspend to disk, but doesn't work on my
      # normal intel laptop
      hibernate.enable = true;
      hybrid-sleep.enable = true;
    };

    # Cleanup coredumps
    #coredump.extraConfig = "MaxUse=250m";
    coredump.settings.Coredump = {
      MaxUse = "250m";
      ProcessSizeMax = "250m"; # MaxUse alone still allows a single huge file
    };
    slices.anti-hungry.sliceConfig = {
      CPUAccounting = true;
      CPUQuota = "50%";
      MemoryAccounting = true; # Allow to control with systemd-cgtop
      MemoryHigh = "50%";
      MemoryMax = "75%";
      MemorySwapMax = "50%";
      MemoryZSwapMax = "50%";
    };
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html)
  system.stateVersion = "24.05"; # Did you read the comment?

})
]
