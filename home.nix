[
({config, pkgs, inputs, lib, ...}:
let
  cbqn-native = import ./pkgs/cbqn.nix pkgs;
  username = "brian";
  homeDir = "/home/${username}";
  sessionVariables = {
    SINGELI_PATH = inputs.singeli;

    # For running the java application singeliPlayground
    GSETTINGS_SCHEMA_DIR = "${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}/glib-2.0/schemas";
    _JAVA_OPTIONS = "-Dawt.useSystemAAFontSettings=lcd -Djava.util.prefs.userRoot=${config.xdg.configHome}/java";
  };
in {
  home.packages = [
    (pkgs.writeShellScriptBin "sing" ''
      if [ ! $@ == "" ]; then
        mkdir --parents out
        ${cbqn-native}/bin/bqn ${inputs.singeli}/singeli --out out/out.c --deplog out/log.txt $@
        ${pkgs.llvmPackages_19.clangWithLibcAndBasicRtAndLibcxx}/bin/clang out/out.c -o out/a.out
        out/a.out
        rmdir out 2>/dev/null
      else
        ${cbqn-native}/bin/bqn ${inputs.singeli}/singeli --help
      fi
    '')

    pkgs.jdk25 # javac for SingeliPlayground
  ];

  programs.bash.initExtra = lib.concatStrings (lib.mapAttrsToList (n: v: "export ${n}=\"${v}\"\n") sessionVariables); # I couldn't get home.sessionVariables working. Found this solution here: https://github.com/nix-community/home-manager/issues/1011
  home = {inherit sessionVariables;};

  programs.bash.shellAliases = {
    singplay = "${pkgs.nixgl.nixGLIntel}/bin/nixGLIntel ${homeDir}/proj/singeliPlayground/run ${cbqn-native}/bin/bqn ${inputs.singeli}";
    singeli = "${cbqn-native}/bin/bqn ${inputs.singeli}/singeli";
  };
})
({ config, pkgs, pkgs-stable, pkgs-unstable, lib, inputs, winUser, nixPath, sojuConfigFile, substituters, ...}:
let
  nix-watch         = inputs.nix-watch        .packages.${pkgs.stdenv.hostPlatform.system}.default;
  home-manager      = inputs.home-manager     .packages.${pkgs.stdenv.hostPlatform.system}.home-manager;
  nixos-conf-editor = inputs.nixos-conf-editor.packages.${pkgs.stdenv.hostPlatform.system}.nixos-conf-editor;
  k                 = inputs.k                .packages.${pkgs.stdenv.hostPlatform.system}.k;
  boomer            = inputs.boomer           .packages.${pkgs.stdenv.hostPlatform.system}.default;
  mikan             = inputs.mikan            .packages.${pkgs.stdenv.hostPlatform.system}.default;
  #agda-unimath      = inputs.agda-unimath     .packages.${pkgs.stdenv.hostPlatform.system}
  #  .agda-unimath.overrideAttrs (old: {
  #    dontBuild = true;
  #  });


  cbqn-native = import ./pkgs/cbqn.nix pkgs;
  username = "brian";
  homeDir = "/home/${username}";
  confPath = "${homeDir}/proj/brian-nixos-config";

  #soju = {
  #  username = "brian-e";
  #  password = "unsecure-password-because-am-local";
  #};

  startup = pkgs.writeShellScriptBin "startup" ''
    ${pkgs.paperview}/bin/paperview ${homeDir}/proj/wallpapers/frames2 3
  '';

  # Python with scientific libraries
  python3 = pkgs-stable.python3.withPackages (p: with p;[
    yt-dlp-light pyperclip # These are dependencies of my youtube song downloader for my playlist, which is used by the I3 shortcut $mod+Control+Shift+m
    numpy matplotlib sympy pandas # Me want very much. Used often
    #jupyter ipython ipykernel # Jupiter and dependencies
    mpmath # Arbitrary precision math
    scipy # Lots of mathy functions like eigenvalues and curve fitting
    pycparser # C-headeer-to-bqn

    # All for the uni project "Odini"
    psycopg
    fastapi
    pydantic
    pydantic-settings
    uvicorn
    python-dotenv
    google-cloud-storage
    python-magic
    pandas
    xarray
    dependency-injector
    requests
    netcdf4
    bottleneck
    openpyxl
    odfpy
    xlrd
    (pkgs.callPackage ./pkgs/pangaeapy.nix p)
    ruff pytest pip psycopg2 layoutparser transformers torch torchvision # Odini
  ]);

  python3-history-wrap = pkgs.writeShellScriptBin "python3" ''
    PYTHON_HISTORY=${config.xdg.dataHome}/python3-history ${python3}/bin/python "$@"
  '';

  sessionVariables = {
    NIXPKGS_ALLOW_UNFREE = "1"; # --impure is needed anyway for this to take effect, so I don't believe this is unsafe
    ADW_DISABLE_PORTAL = "1"; # For dark mode for some reason https://discourse.nixos.org/t/setting-theme-for-gnome-apps-to-dark-when-gnome-desktop-is-disabled/71921/10

    DO_NOT_TRACK = "true"; # Disables some telemetry, like Github's gh command https://docs.github.com/en/github-cli/github-cli/github-cli-telemetry

    ZDOTDIR = config.programs.zsh.dotDir;

    GOPATH="${config.xdg.stateHome}/go";
    GOMODCACHE="${config.xdg.cacheHome}/go/pkg/mod";
    GOTELEMETRYDIR="/dev/null";

    # Moves .compose-cache created by alacritty's XCompose dependency
    XCOMPOSECACHE = "${config.xdg.cacheHome}/x11/xcompose";

    # NodeJS
    NODE_REPL_HISTORY = "${config.xdg.dataHome}/nodejs-history";
    NODE_REPL_HISTORY_SIZE = "10000";

    # Define the terminal prompt
    # Old: \n\[\033[1;32m\][\[\e]0;\u@\h: \w\a\]\u@\h:\w]\$\[\033[0m\]
    # Old: [brian@brians-laptop:~/proj/brian-nixos-config]$
    # New: \[\e]0;\w\a\]\[\033[1;32m\]$(if [ "$USER" = "brian" ]; then echo; else echo "$USER:"; fi)$(if [ "$USER" = "brian" -o "$HOME" = "$PWD" ]; then echo; else echo ":"; fi)$(if [ "$HOME" = "$PWD" ]; then echo; else dirs; fi)$ \[\033[0m\]
    # New: ~/proj/brian-nixos-config$
    PS1 =let
      # https://en.wikipedia.org/wiki/ANSI_escape_code
      ESCSeq = x: Wrap"\\033[${builtins.concatStringsSep";"x}m";
      Wrap = x:"\\[${x}\\]";
      effect = {
        normal = "0";
        bold = "1";
        dim = "2";
        italic = "3";
        Underline = "4";
      };
      color = {
        green = "32";
      };
      WindowTitle = x: Wrap"\\e]0;${x}\\a";
      path = "\\w";
      user = "\\u";
    in "\n"
    + WindowTitle path
    + ESCSeq[effect.bold color.green]
    + ''\$(if [ \"\$USER\" = \"${lib.escapeShellArg username}\" ]; then echo; else echo \"\$USER:\"; fi)''
    + ''\$(if [ \"\$USER\" = \"${lib.escapeShellArg username}\" -o \"\$HOME\" = \"\$PWD\" ]; then echo; else echo \":\"; fi)''
    + ''\$(if [ \"\$HOME\" = \"\$PWD\" ]; then echo; else dirs; fi)''
    + "$ " + ESCSeq[effect.normal];

    EDITOR = "codium";
    BROWSER = "firefox";
    TERMINAL = "alacritty";
    NH_FLAKE = "${homeDir}/nixos";
    NIX_PATH = lib.concatStringsSep ":" nixPath;

    # VSCodium keeps settings and extensions here instead of ~/.vscode-oss. Source: https://github.com/oscar370/nixos/blob/master/home/xdg.nix
    VSCODE_PORTABLE = "${homeDir}/.config/VSCodium";
    VSCODE_CLI_DATA_DIR = "${homeDir}/.config/VSCodium/cli";
    VSCODIUM_PORTABLE = "${homeDir}/.config/VSCodium";
    VSCODIUM_CLI_DATA_DIR = "${homeDir}/.config/VSCodium/cli";

    GNUPGHOME = "${config.xdg.dataHome}/gnupg"; # moved .gnupg
    PULSE_COOKIE = "${config.xdg.cacheHome}/pulse/cookie"; # Made by firefox once in a while

    CARGO_HOME = "${config.xdg.dataHome}/cargo";
    DOCKER_CONFIG = "${config.xdg.configHome}/docker";
    NPM_CONFIG_CACHE = "${config.xdg.cacheHome}/npm";
    XAUTHORITY = "/var/run/lightdm/brian/xauthority";
  };

  vscodeCustom = pkgs.vscode-with-extensions.override {
    vscode = pkgs.vscodium;
    vscodeExtensions = with pkgs.vscode-extensions; [
      ms-dotnettools.vscode-dotnet-runtime
      ms-python.python # Python extension
      #ziglang.vscode-zig
      esbenp.prettier-vscode
      formulahendry.code-runner
      pkgs.vscode-extensions."13xforever".language-x86-64-assembly
      bradlc.vscode-tailwindcss
      ms-python.debugpy
      jnoortheen.nix-ide
      ritwickdey.liveserver
      #golang.go
      #github.copilot
      #github.copilot-chat
      rust-lang.rust-analyzer
      leanprover.lean4  tamasfe.even-better-toml # even-better-toml is a dependency for lean4 extension
      hediet.vscode-drawio
      pkgs.vscode-extensions.myriad-dreamin.tinymist # Typst
      rocq-prover.vsrocq
      tekumara.typos-vscode

      # P5 Odini linting and stuff
      charliermarsh.ruff
    ] ++ (
      let I=builtins.elemAt; L=lib.licenses; in pkgs.vscode-utils.extensionsFromVscodeMarketplace (
        map (x: { name=I x 0; publisher=I x 1; meta.license = I x 2; version=I x 3; sha256=I x 4;} )
        [ # All licenses here have been manually checked by Brian Ellingsgaard ONCE. They will not be rechecked
          #[ "inform-6"                    "natrium729"    L.mit       "latest" "sha256-ILCSrcVb3o9y+0i3ap7RC+nzqSniQaFlULd8RedM5bU="  ]
          #[ "inform-7"                    "natrium729"    L.mit       "latest" "sha256-p/bO2+3SZVFNpIRz73oRfHU8yHlg/1JlusETO+MBRg0="  ]
          #[ "vscode-stripe"               "Stripe"        L.mit       "latest" "07jwjzya4961w7mz8gpjw1300bigzpn2k8pqdng6k9b72jij80la" ]
          [ "bqn"                         "mk12"          L.mit       "latest" "sha256-ccs+jTqL5SoYZziuaodWbzD/HIXHatwzhUTPzCAz32E="  ]
          [ "newline"                     "chang196700"   L.mit       "latest" "sha256-LRLQWoiAKo3z8dcho4n6RFEtDd/tsOkEeiOXbnTvPgA=" ]
          [ "tws"                         "jkiviluoto"    L.mit       "latest" "0aj58iasgnmd2zb7zxz587k9mfmykjwrb8h7hfvpkmh76s9bj4y5" ] # Trailing white space
          #[ "todo-tree"                   "Gruntfuggly"   L.mit       "latest" "0yrc9qbdk7zznd823bqs1g6n2i5xrda0f9a7349kknj9wp1mqgqn" ]
          #[ "suteppu"                     "Itsakaseru"    L.mit       "latest" "1z0zkznwwm0z1vyq2wsw9rf1kg8pfpb3rl7glx0zp3aq8sxvnfsf" ]
          #[ "slint"                       "Slint"         L.agpl3Only "latest" "sha256-whai8bvL+IJdeKe4/AFFQJ3bXrLvg7Ui8CGWpIbZpf8="  ]
          [ "ols"                         "DanielGavin"   L.mit       "latest" "sha256-X2Tp0rsPp0UoKW4Yz7Ht/7b1zO0bL92u6CtyKRy+hDY=" ] # Odin
          [ "vscode-lowercase"            "ruiquelhas"    L.mit       "latest" "03kwbnc25rfzsr7lzgkycwxnifv4nx04rfcvmfcqqhacx74g14gs" ]
          #[ "chatgpt-copilot"             "feiskyer"     L.ISC       "latest" "0766vq07gjxgh4xpflzmrcx55i6b9w4hk5zg8yirvgfjscv5gvxv" ]
          [ "vscode-apl-language-client"  "OptimaSystems" L.mit       "latest" "050nn7f6gfzskq1yavqdw77rgl1lxs3p8dqkzrmmliqh5kqh2gr8" ]
          [ "vscode-apl-language"         "OptimaSystems" L.mit       "latest" "003n637vskbi4wypm8qwdy4fa9skp19w6kli1bgc162gzcbswhia" ]
          #[ "vscode-autohotkey-plus-plus" "mark-wiemer"   L.unfreeRedistributable "latest" "sha256-55eHm1m3PsCzAkCMubTqeK+e7a64UfI6Svmn1owm0Yc=" ] # I could label this as MIT with extra flags for more license information, but one asset is not explicitly labled re-distributable so I decided to use non-redistributable label
          #[ "i3"                          "dcasella"      L.asl20     "latest" "0z7qj6bwch1cxr6pab2i3yqk5id8k14mjlvl6i9f0cmdsxqkmci5" ]
          #[ "idris-vscode"                "meraymond"     L.mit       "latest" "0yam13n021lmc93m8rpw96ksci0jshfrlnnfdk1q9yqrxydy6320" ]
          [ "agda-mode"                   "banacorn"      L.mit       "latest" "sha256-rz3Ehq/2AewE5ADYHVk8pHICSWO58i8v+nBwzkFkGCY=" ]
          #[ "als-wasm-loader"             "qbane"         L.mit       "latest" "sha256-eUYqWL1rgO1QJnflFK17mhtuaHQ/G66fj2/8jLYWSNM=" ]
          #[ "vscode-antlr4"               "mike-lischke"  L.mit       "latest" "sha256-PQHN2INJnX+vOWMgubooTtJHklbaioiTA/heXoObORs=" ]
          [ "toggle-zen-mode"             "fudd"          L.mit       "latest" "sha256-3YGyzbYfaXx4xKWFjFBiXgKbvw2+Aw8cuXSHtk73SUY=" ]
        ]
      )
    );
  };
  rocq-monae-prepared = pkgs.applyPatches {
    name = "monae";
    src = inputs.rocq-monae;
    postPatch = ''
      substituteInPlace .nix/coq-overlays/monae/default.nix \
        --replace-fail "mathcomp.fingroup" "mathcomp.finite-group"
    '';
  };
in
{
  imports = [ inputs.nvf.homeModules.default ];
  programs.nvf = {
    enable = true;
    # your settings need to go into the settings attribute set
    # most settings are documented in the appendix
    settings = {
      vim = {
        viAlias = false;
        vimAlias = true;
        lsp = {
          enable = true;
        };
        languages = {
          rust      .enable = true;
          nix       .enable = true;
          clang     .enable = true; # C/C++
          typescript.enable = true; # JS/TS
          python    .enable = true;
          zig       .enable = true;
          markdown  .enable = true;
          html      .enable = true;
        };
      };
    };
  };

  home.activation = { # It's complicated, refer to: https://home-manager-options.extranix.com/?query=home.activation&release=release-25.05

    # Does the following commands to deal with soju database requiring a user Halloy can use (I believe)
    # nix shell nixpkgs#soju
    # sojudb -config /nix/store/...-soju.conf create-user brian
    ##sojuHalloyUser = lib.hm.dag.entryAfter [ "writeBoundary" "installPackages" "soju" ] ''
    ##  run echo ${soju.password} | run ${pkgs.soju}/bin/sojudb -config ${sojuConfigFile} create-user ${soju.username} 2> /dev/null || true
    ##'';

    # Sets up repositories for my projects, cloning only if missing, automatically
    # TODO: Only try cloning if connected to wifi
    # TODO: warn when a repository is removed from the list but still exists with state (autodelete if no state exists). State includes hidden files, new files, and non-default files found in .git folder
    makeRepos = let
      proj = "${homeDir}/proj";
      G = "https://github.com";
      repositories_I_play_with = {
        brian-nixos-config     = { path = proj ; repo = "${G}/Brian-ED/brian-nixos-config"    ;};
        rayed-bqn              = { path = proj ; repo = "${G}/Brian-ED/rayed-bqn"             ;};
        brian-i3-config        = { path = proj ; repo = "${G}/Brian-ED/brian-i3-config"       ;};
        raylib-bqn             = { path = proj ; repo = "${G}/Brian-ED/raylib-bqn"            ;};
        bqnserver              = { path = proj ; repo = "${G}/Brian-ED/bqnserver"             ;};
        "Brian-ED.github.io"   = { path = proj ; repo = "${G}/Brian-ED/Brian-ED.github.io"    ;};
        rayed-bqn-docs         = { path = proj ; repo = "${G}/Brian-ED/rayed-bqn-docs"        ;};
        tagarin                = { path = proj ; repo = "${G}/Brian-ED/tagarin"               ;};
      };
      cloneCommands = lib.mapAttrsToList (name: {path, repo}: ''
        if [ ! -d ${path}/${name} ]; then
          run ${pkgs.git}/bin/git clone ${repo} ${path}/${name}
        fi
      '') repositories_I_play_with;
    in lib.hm.dag.entryAfter [ "writeBoundary" "installPackages" "git" ] ''
      if [ ! -d ${proj} ]; then
        run mkdir ${proj}
      fi
      ${lib.concatStrings cloneCommands}
      if [ ! -d ${proj}/singeliPlayground ]; then
        run ${pkgs.git}/bin/git clone "${G}/dzaima/singeliPlayground" ${proj}/singeliPlayground
        run ln -s "${proj}/UIClone" "${proj}/UI"
        run ${pkgs.git}/bin/git -C "${proj}/singeliPlayground" submodule update --init UIClone
        run ${python3}/bin/python3 ${proj}/singeliPlayground/build.py
      fi
      if [ ! -d ${homeDir}/.config/i3 ]; then
        run ln -s ${proj}/brian-i3-config ${homeDir}/.config/i3
      fi
    '';
  };

  home.keyboard = { # Keyboard configuration. Set to `null` to disable Home Manager keyboard management
    layout  = "fo,bqn";  # If `null`, then the system configuration will be used. This defaults to `null` for state version ≥ 19.09 and `"us"` otherwise
    model   = "";
    options = [ "grp:lswitch" ];  # X keyboard options; layout switching goes here
    variant =  ""; # X keyboard variant. If `null`, then the system configuration will be used. This defaults to `null` for state version ≥ 19.09 and `""` otherwise
  };

  gtk.gtk4.theme = null; # Weird requirement by nixpkgs because my nixos version is old

  home.pointerCursor = { # Cursor configuration. Top-level options declared under this submodule are backend independent options. Options declared under namespaces such as `x11` are backend specific options. By default, only backend independent cursor configurations are generated. If you need configurations for specific backends, you can toggle them via the enable option. For example, [](#opt-home.pointerCursor.x11.enable) will enable x11 cursor configurations. Note that this will merely generate the cursor configurations. To apply the configurations, the relevant subsytems must also be configured. For example, [](#opt-home.pointerCursor.gtk.enable) will generate the gtk cursor configuration, but [](#opt-gtk.enable) needs to be set for it to be applied
    enable = true; # Whether to enable cursor config generation
    dotIcons.enable = false; # Whether to enable `.icons` config generation for `home.pointerCursor`
    gtk.enable = true; # TODO: Whether to enable gtk config generation for `home.pointerCursor`
    name = "Vanilla-DMZ";  # The cursor name within the package
    package = pkgs.vanilla-dmz; # Package providing the cursor theme
    size = 32; # The cursor size
    x11 = {
      enable = true; # Whether to enable x11 config generation for home.pointerCursor
      defaultCursor = "left_ptr"; # TODO: try "X_cursor" # The default cursor file to use within the package
    };
  };

  home.language = { #  Language configuration. All options are null or string
    address     = "fo_FO.UTF-8"; # The language to use for addresses
    base        = "fo_FO.UTF-8"; # The language to use unless overridden by a more specific option
    collate     = "fo_FO.UTF-8"; # The language to use for collation (alphabetical ordering)
    ctype       = "fo_FO.UTF-8"; # Character classification category
    measurement = "fo_FO.UTF-8"; # The language to use for measurement values
    messages    = "fo_FO.UTF-8"; # The language to use for messages, application UI languages, etc
    monetary    = "fo_FO.UTF-8"; # The language to use for formatting currencies and money amounts
    name        = "fo_FO.UTF-8"; # The language to use for personal names
    numeric     = "fo_FO.UTF-8"; # The language to use for numerical values
    paper       = "fo_FO.UTF-8"; # The language to use for paper sizes
    telephone   = "fo_FO.UTF-8"; # The language to use for telephone numbers
    time        = "fo_FO.UTF-8"; # The language to use for formatting times
  };

  home.username = username;
  home.homeDirectory = homeDir;
  home.stateVersion = "24.11"; # You should not change this value, even if you update Home Manager

  # Install Nix packages
  home.packages = [
    home-manager      # Have home manager manage itself
    python3-history-wrap
    (pkgs.writeShellScriptBin "mikan" ''
      ${mikan}/bin/mikan --compile-dir="${config.xdg.cacheHome}/agda" $@
    '')
  ] ++ (with pkgs; [
    (writeShellScriptBin "agda" ''
      ${agda.withPackages (p: [ p.standard-library p.cubical ])
        }/bin/agda --compile-dir="${config.xdg.cacheHome}/agda" $@
    '')
    (writeShellScriptBin "mount-hard-drive" ''
      sudo cryptsetup luksOpen /dev/disk/by-uuid/41782a7f-3269-433b-8beb-c74fba89ef2d a
      sudo mount /dev/mapper/a /mnt/hard-drive
    '')
    # Credit to dzaima https://codeberg.org/dzaima/dotfiles/src/branch/main/bin/real#
    (writeShellScriptBin "real" ''
      if [[ $# == 0 ]]; then
        a="."
      else
        a="$1"
      fi
      echo "$a"

      function pathcat() {
        (cd -- "$1" && realpath -s -- "$2")
      }

      if [ -e "$a" ]; then
        b="$(pathcat "." "$a")"
      else
        b="$(which "$a")"
      fi
      if [[ "$a" != "$b" ]]; then
        echo "→ $b"
      fi

      if [ -f "$b" ]; then
        while [[ -h "$b" ]]; do
          b="$(pathcat `dirname "$b"` `readlink -n "$b"`)"
          echo "→ $b"
        done
        ${file}/bin/file "$b"
        echo -n 'size: '; bs -HQD2 "$b"
      fi
      ''
    )
    # Credit to dzaima https://codeberg.org/dzaima/dotfiles/src/branch/main/bin/debug-args
    (writeShellScriptBin "debug-args" ''
      i=0
      for x in "$@"; do
        printf '[%d]: %s\n' "$i" "`printf "%s" "$x" | jq -Rs '.'`"
        ((i++))
      done
      true
    ''
    )
    #(import ./pkgs/todool.nix {inherit (pkgs) lib appimageTools fetchurl;}) # xdg issues
    zulip
    boomer
    rocq-monae-prepared
    (pkgs.rocq-core.withPackages (
      ps: with ps; [
        stdlib
        vsrocq-language-server
        mathcomp mathcomp-boot mathcomp-fingroup
        bignums
        hierarchy-builder
        rocq-elpi
        (pkgs.callPackage ({
          mkRocqDerivation,
          mathcomp, mathcomp-analysis, mathcomp-infotheo,
          hierarchy-builder,
          coq,
          equations,
          ...
        }:

        mkRocqDerivation {
          pname = "monae";
          owner = "affeldt-aist";
          version = "0.9.2";
          #releaseRev = v: "0.9.2";
          release."0.9.2".hash = "sha256-CHr+mIwrI/rhzPh6XKMMtunQ0aBJPYxS1tIzm7zBMKA=";

          propagatedBuildInputs = [
            mathcomp mathcomp-analysis mathcomp-infotheo
            hierarchy-builder
            coq
            equations
          ];
        }) ps)
      ]
    ))
    spotify
    discord
    stripe-cli
    qpwgraph # A graph view of PipeWire devices
    gtrash # For making it so I can avoid deleting files right away, and instead trash them
    odin ols
    nixd
    qbe # Compiler backend
    gnome-screenshot
    ride # Dyalog APL stuff (moved Dyalog to aliases to supply arguments)
    duf              # Disk utility
    cryptsetup       # For decrypting my LUKS encrypted harddrive
    qbittorrent-enhanced # BitTorrent client
    pastel            # Command-line tool to generate, analyze, convert and manipulate colors
    bat eza nushell # Some things I've been trying to improve the terminal. Bad so far
    xcolor            # color-pick shortcut for i3
    feh                    # background starter initialized in i3
    libnotify # Notif for low battery in i3
    rofi              # Used by i3 for fancy UI
    xev          # I use this for testing button presses on i3
    xbacklight   # Modify device brightness, xrandr can only modify software brightness
    brightnessctl      # For i3 brightness without sudo
    alacritty         # Terminal that loads quickly
    xdotool           # Useful for automating tasks
    lxappearance      # GTK theme switcher, useful for i3
    #rustdesk          # Remote control. Useful for helping family
    fd                # Since I forget how to use the `find` command every time, I replaced it with fd, which lists files recursively as a flat list that i can then egrep
    gnome-clocks      # Needed a timer
    keepassxc         # Password manager. TODO: Needs to be configured
    rlwrap            # Useful to make Dyalog be a more classic repl
    baobab            # Drive space tree-like view
    obsidian          # Unfree package. Can only use for non-profit
    #zoom             # Heavy meeting app I use rarely
    nodejs            # Javascript interpreter
    haruna            # Video player
    audacious         # For playing music
    xkill             # For easily killing/stopping programs
    #( # Rust stuff
    #  #rustc cargo
    #  inputs.fenix.packages.${stdenv.hostPlatform.system}.latest.withComponents [ # "latest" can be replaced with "stable" and "beta"
    #    "cargo"
    #    "rustc"
    #    "rust-src"
    #  ]
    #)
    #zig zls           # Zig stuff
    nemo-with-extensions # File explorer
    ffmpeg            # This is a dependency of my youtube song downloader for my playlist, which is used by the I3 shortcut $mod+Control+Shift+m
    xclip             # Clipboard utility
    unzip
    xed-editor
    outfieldr # tldr command for better man pages
    gnome-system-monitor
    paperview
    startup
    pavucontrol        # Audio interface
    gmetronome
    llvmPackages_22.clangWithLibcAndBasicRtAndLibcxx llvmPackages_22.clang-manpages # Will remove later, temporary till I fix permission issues with using zig for building with make
    arc-theme          # Dark theme related: Arc-Dark GTK theme
    gnome-themes-extra # Dark theme related: Includes Adwaita-dark
    simplescreenrecorder # My favorite recording software
    bqn386 apl386 # BQN and APL font
    cbqn-native
    #go gopls

    # P5
    #terraform google-cloud-sdk
  ]);

  # manages dotfiles
  home.file = import ./home-files.nix {inherit config lib pkgs substituters;}; # agda-unimath

  home = {inherit sessionVariables;};

  #i18n.glibcLocales = pkgs.glibcLocales.override {
  #  allLocales = false;
  #  locales = [ "fo_FO.UTF-8/UTF-8" ];
  #};

  gtk = {
    enable = true;
    theme = {
      name = "Arc-Dark";
      package = pkgs.arc-theme;
    };

    iconTheme = {
      name = "Papirus-Dark";  # Optional: use a matching dark icon set
      package = pkgs.papirus-icon-theme;
    };

    cursorTheme = {
      name = "Adwaita";       # Optional: default cursor
      package = pkgs.gnome-themes-extra;
    };
  };

  programs.firefox = {
    enable = true;
    configPath = "${config.xdg.dataHome}/mozilla/firefox";
  };

  programs.fzf.enable = true;

  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [
      wlrobs
      obs-backgroundremoval
      obs-pipewire-audio-capture
    ];
  };

  nix.assumeXdg = true;
  home.preferXdgDirectories = true;

  # Dark mode for apps that respect XSettings
  xdg = {
    userDirs = let dataByBadApps = "${config.xdg.stateHome}/dataByBadApps"; in {
      desktop = "${dataByBadApps}/Desktop";
      documents = "${dataByBadApps}/Documents";
      videos = "${dataByBadApps}/Videos";
      music = "${dataByBadApps}/Music";
      publicShare = "${dataByBadApps}/Public";
      templates = "${dataByBadApps}/Templates";
      pictures = "${homeDir}/pics";
      projects = "${homeDir}/proj";
      download = "${homeDir}/downloads";
    };
    enable = true;
    mime.enable = true;
    desktopEntries.nemo = {
      name = "Nemo";
      exec = "${pkgs.nemo-with-extensions}/bin/nemo";
    };
    mimeApps = {
      enable = true;
      defaultApplications = {
        "inode/directory" = [ "nemo.desktop" ];
        "application/x-gnome-saved-search" = [ "nemo.desktop" ];
      };
    };
  };
  #dconf.settings = {
  #  "org/cinnamon/desktop/applications/terminal" = {
  #    exec = "alacritty";
  #  };
  #  "org/gnome/desktop/interface".color-scheme = "prefer-dark"; # Turns gtk apps to dark mode # TODO Remove when you add Stylix again
  #  "org/cinnamon/desktop/interface" = {
  #    can-change-accels = true;
  #  };
  #};

  stylix = {
    enable = false;
    targets = builtins.listToAttrs <| map (n: {name=n; value.enable = false;}) [
      "vscodium"
      "alacritty"
      "gtk"
      "gtksourceview"
      "i3"
      "kde" # Disabled to allow background image to be a symlink
    ];
    base16Scheme = "${pkgs.base16-schemes}/share/themes/da-one-gray.yaml";

    image = config.lib.file.mkOutOfStoreSymlink "${config.xdg.userDirs.pictures}/background.png";
    polarity = "dark";
    fonts = let
      monospace = { package = pkgs.bqn386; name = "BQN 386"; };
    in {
      inherit monospace;
      serif = monospace;
      sansSerif = monospace;
      emoji = monospace;
    };
  };

  # Directories that are expected to exist but no program creates
  systemd.user.tmpfiles.rules = [
    "d ${config.xdg.stateHome}/bash - - - -" # programs.bash.historyFile above
    "d /home/brian/.config/steam-home 0700 - - -" # steam-home in configuration.nix
  ];

#  systemd.user.services.onstartBrian = {
#    Unit = {
#      Description = "On-start script";
#      PartOf = [ "graphical-session.target" ];
#      After = [ "graphical-session.target" ];
#    };
#    Service = {
#      ExecStart = lib.getExe startup;
#      Restart = "on-failure";
#    };
#    Install = {
#      WantedBy = [ "graphical-session.target" ];
#    };
#  };

  services = {

    udiskie = { # Automatically mount usbs
      enable = true;
      settings = {
          # workaround for
          # https://github.com/nix-community/home-manager/issues/632
          program_options = {
              file_manager = "${pkgs.nemo-with-extensions}/bin/nemo";
          };
      };
    };
    # TODO Remove when adding stylix
    xsettingsd = {
      enable = true;
      settings = {
        "Net/ThemeName" = "Arc-Dark";
        "Net/IconThemeName" = "Papirus-Dark";
        "Gtk/CursorThemeName" = "Adwaita";
      };
    };
    home-manager.autoExpire = {
      enable = true;
      timestamp = "-30 days";
      frequency = "monthly";
      store = {
        cleanup = true;
        options = "--delete-older-than 30d";
      };
    };
    restic2 = {
      enable = true;
      backups.localbackup = {
        insecureNoPassword = true;
        repository = "/mnt/hard-drive/restic-backup";
        paths = [
          "/home"
        ];
        exclude = [
          "/home/*/.cache"
        ];
        pruneOpts = [
          "--keep-daily 7"
          "--keep-weekly 5"
          "--keep-monthly 12"
          "--keep-yearly 75"
        ];
      };
    };
  };
  programs.i3status = {
    enableDefault = false; # Whether or not to enable the default configuration.   boolean
    enable = true;
    general = {
      colors = true;
      interval = 5;
    };
    modules = let
      Indices = l: lib.range 0 (builtins.length l);
      format = l: builtins.listToAttrs (
        lib.zipListsWith
          (nameSetting: i: {
            name = builtins.elemAt nameSetting 0;
            value = {
              position = (builtins.length l) - i; # This len-index is just flipping the list, so top down is right to left on i3status
              settings = builtins.elemAt nameSetting 1;
            };
          })
          l (Indices l));
    in format [ # Modules to add to i3status {file}`config` file. See {manpage}`i3status(1)` for options.   attribute set of (submodule)
      ["tztime local" {
        format = "%d-%m-%Y %H:%M:%S";
      }]
      ["volume master" {
        format = "♪ %volume";
        format_muted = "♪ %volume"; # Turns yellow, so no need to have a different format
        device = "pulse:alsa_output.pci-0000_00_1f.3-platform-skl_hda_dsp_generic.HiFi__Speaker__sink"; # Find device name by finding ID of main sink device via `wpctl status` on the * row, then `wpctl inspect TheIDYouFound` and find "node.name = ...", and "..."" is your device name that you put after "pulse:"" here
      }]
      ["battery all" {
        format = "%status %percentage";
      }]
      ["load" {
        format = "LOAD %1min";
      }]
      ["memory" {
        format = "RAM %used";
#       format = "%used | %available"; # Default
        threshold_degraded = "10%";
#       threshold_degraded = "1G"; # Default
        format_degraded = "MEMORY: %free";
#       format_degraded = "MEMORY < %available"; # Default
      }]
      ["disk /" {
        format = "DISK %avail";
      }]
      ["ipv6" {
        format_down = "";
      }]
      ["wireless _first_" {
        format_up = "W:%quality %ip";
        format_down = "";
      }]
      ["ethernet _first_" {
        format_up = "E: %ip (%speed)";
        format_down = "";
      }]
    ];
  };

  programs.nh = {
    enable = true;
    package = pkgs.nh;
    homeFlake = "${confPath}#brian";
    osFlake = "${confPath}#brians-laptop";
    darwinFlake = "${confPath}#macOSIntel";
    clean = {
      enable = true;
      dates = "monthly";
      extraArgs = "--keep 3 --keep-since 30d --optimize";
    };
  };

  programs.zsh = {
    inherit sessionVariables;
    enable = true;
    autocd = true;
    cdpath = [ winUser ]; # List of paths to autocomplete calls to cd
    prezto = {
      enable                = true;
      autosuggestions.color = "fg=blue";
      caseSensitive         = false;
      color                 = true;
      editor = {
        dotExpansion  = true; # converts .... to ../..
        keymap        = "vi";
        promptContext = true; # null or bool
      };
      #extraConfig     = "";
      #extraFunctions  = "";
      #extraModules    = "";
      git.submoduleIgnore = "untracked";
      gnuUtility.prefix   = "!";
      historySubstring = {
        foundColor    = "fg=red";
        globbingFlags = "Brian";
        notFoundColor = "fg=black";
      };
      prompt = {
        pwdLength     = "short";
        showReturnVal = true;
        theme         = "sorin";
      };
      utility.safeOps = true;
    };
    history = {
      append                = true;
      expireDuplicatesFirst = false;
      extended              = true;
      findNoDups            = true;
      ignoreAllDups         = false; # Duplicate of any command in the history
      ignoreDups            = true; # Only previous command
      ignorePatterns        = [];
      ignoreSpace           = true; # Terrible field name. This ignores lines starting with a space. Useful for when you intentionally want to keep a command out of history
      save                  = 10000; # max lines in memory
      size                  = 500000; # max lines in file
      saveNoDups            = false;
      share                 = false;
    };
    historySubstringSearch = {
      enable        = true;
      searchDownKey = [ "^[[A" ];
      searchUpKey   = [ "^[[B" ];
    };
    antidote = {
      enable = true;
      plugins = [];
      useFriendlyNames = true;
    };
    setOptions = [
      "RM_STAR_WAIT"
      "NO_BEEP"
    ];
    enableCompletion = true;
    dotDir = "${config.xdg.configHome}/zsh";
    fastSyntaxHighlighting.enable = true;
    #syntaxHighlighting.enable = true; # Supports other highlighters https://search.nixos.org/options?channel=26.11&query=programs.zsh.syntaxHighlighting.highlighters&source=home_manager&type=options https://github.com/zsh-users/zsh-syntax-highlighting/blob/master/docs/highlighters.md
    plugins = [
      #{
      #  file      = "";
      #  functions = "";
      #  name      = "";
      #  src       = "";
      #}
    ];
    shellAliases = config.programs.bash.shellAliases;
    shellGlobalAliases = {}; # Macros
  };

  #xsession = {
  #  windowManager.i3 = {
  #    enable = true;
  #    config = null;
  #    extraConfig = builtins.readFile "${inputs.brian-i3-config}/config";
  #  };
  #};

  programs.bash = {
    enable = false;

    # I added the 2 top lines here from .profile so i could remove it, the .profile is found here: https://github.com/nix-community/home-manager/blob/release-26.05/modules/programs/bash.nix
    initExtra = ''
      . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
    ''
    + (lib.concatStrings (lib.mapAttrsToList (n: v: "export ${n}=\"${v}\"\n") sessionVariables)) # I couldn't get home.sessionVariables working. Found this solution here: https://github.com/nix-community/home-manager/issues/1011
    + config.programs.bash.profileExtra;

    historyFile = "${config.xdg.stateHome}/bash/history";
    historyFileSize = 1000*1000*10;

    historyIgnore = [ "ls" ];

    shellAliases = let
      cleanAfterHomeRebuild =
        "${pkgs.coreutils-full}/bin/rm ${homeDir}/.mozilla/native-messaging-hosts/.keep" +
        " && ${pkgs.coreutils-full}/bin/rmdir ${homeDir}/.mozilla/native-messaging-hosts/" +
        " && ${pkgs.coreutils-full}/bin/rmdir ${homeDir}/.mozilla";
# TODO print at rebuild that files not in the below list should be handled.
#".cache"
#".config"
#".local"
#"backup"
#"Desktop"
#"Documents"
#"Downloads"
#"Pictures"
#"proj"
    in rec {
      volup = "wpctl set-volume $(wpctl status | egrep Speaker | grep -oE '[0-9]+' | head -n 1) 10%+";
      addsong = "${python3}/bin/yt-dlp --format 251 --extract-audio --audio-format mp3 --audio-quality 0 --paths ${winUser}/Music/ $@";
      code = "${vscodeCustom}/bin/codium";
      fix-nix-hash = "${pkgs.nix}/bin/nix hash convert --hash-algo sha256 --to nix32 $1"; # give in format sha256-...=

      # Nix build OS things
      NRO = ''${pkgs.nh}/bin/nh os   switch "${confPath}#brians-laptop"'';
      HR  = ''${pkgs.nh}/bin/nh home switch "${confPath}#brian" && ${cleanAfterHomeRebuild}'';
      NROQ = ''sudo ${pkgs.nixos-rebuild-ng}/bin/nixos-rebuild switch --flake "${confPath}#brians-laptop"'';
      HRQ = ''${home-manager}/bin/home-manager switch --flake "${confPath}#brian" && ${cleanAfterHomeRebuild}'';
      NR = "${HR} && ${NRO}"; # Runs home manager first since NRO will ask for sudo when it ends, and I don't want to wait again after providing sudo
      NRQ = "${NROQ} && ${HRQ}"; # Runs home manager last since NROQ will ask for sudo at the start, and I don't want to wait again after providing sudo
      NU = ''${pkgs.nix}/bin/nix flake update --flake "${confPath}"''; # Nix Update

      P = "pwd | ${pkgs.xclip}/bin/xclip -selection clipboard";
      clip = "${pkgs.xclip}/bin/xclip -selection clipboard";
      "←" = "cd ..";
      "," = "cd ~";
      "_" = "cd - >> /dev/null";
      mclocal = "${pkgs.prismlauncher}/bin/prismlauncher --launch 1.21.8 --world 'Sorter Showcase v1.2'";
      aplk = "${pkgs.setxkbmap}/bin/setxkbmap -layout fo,apl -option grp:lswitch";
      bqnk = "${pkgs.setxkbmap}/bin/setxkbmap -layout fo,bqn -option grp:lswitch";
      net = "${pkgs.networkmanager}/bin/nmcli dev wifi && ${pkgs.networkmanager}/bin/nmcli dev wifi connect --ask"; # Find a network to connect to
      netwatch = "watch ${pkgs.networkmanager}/bin/nmcli dev wifi";
      cat = "${pkgs.bat}/bin/bat $@";
      clean30d = "${pkgs.gtrash}/bin/gtrash prune --day 30 && ${pkgs.nh}/bin/nh clean all --optimise --keep-since 30d";
      "wiki" = "${pkgs.kiwix-tools}/bin/kiwix-serve ${homeDir}/backup/wikipedia-local/wikipedia_en_computer_maxi_2024-05.zim --port 2112";

      # ls-like things
      l   = "${pkgs.eza}/bin/eza --color=always --all --classify=always --long --color=always --absolute=on --header --git --git-repos --time-style=relative --total-size --no-permissions --no-user --sort size";
      ls  = "${pkgs.eza}/bin/eza --color=always       --classify=always --across                                                                                                                     --sort extension";
      lsr = "${l} --tree";
      lsrf = "${pkgs.fd}/bin/fd $@";
      navfind = "${pkgs.fzf}/bin/fzf --height 50% --layout reverse --info inline --preview 'bat --color=always --style=full,-grid --line-range=:500 {}' --preview-window right,70%,border-none";

      rm = "${pkgs.coreutils-full}/bin/rm --interactive"; # I want to remind myself before deleting stuff. Also, I shouldn't really use this, instead I should use trashy
      mv = "${pkgs.coreutils-full}/bin/mv --update=none-fail"; # Accidentally deleted a file while moving it. Now, I get an error when moving a file that replaces another file
      tp = "${pkgs.gtrash}/bin/gtrash put $@";
      d = "${pkgs.nix}/bin/nix develop";
      win = "cd ${winUser}";
      lines = "${pkgs.coreutils-full}/bin/wc -l";
      "≠" = lines;
      "⌽" = "${pkgs.coreutils-full}/bin/tac ";

      # Tagging search
      "æ" = "${cbqn-native}/bin/bqn -r -e \"$(${cbqn-native}/bin/bqn ${homeDir}/proj/tagarin/search.bqn)\"";
      dyalog = "${pkgs.dyalog}/bin/dyalog AplCoreName=\"/tmp/aplcore*\" MaxAplCores=4 LOG_FILE_INUSE=0 APLAN_FOR_EDITOR=1 UCMDCACHEFILE=\"${config.xdg.cacheHome}/dyalog/UserCommand{UcmdMajor}{UcmdMinor}.{DyalogMajor}{DyalogMinor}{U|C}{bits}.cache\"";

      temp = ". ${pkgs.writeShellScriptBin "tempDirNor" ''
        if [ ! "$*" == "" ]; then
          mkdir "$*" && cd "$*"
        else
          mkdir --parents temp && cd temp
        fi
      ''}/bin/tempDirNor";
      "temp⁼" = ". ${pkgs.writeShellScriptBin "tempDirInv" ''
        if [ ! "$*" == "" ]; then
          cd .. && rmdir "$*"
        else
          cd .. && rmdir temp
        fi
      ''}/bin/tempDirInv";
    };
  };

  #programs.thunderbird = {
  #  enable = true;
  #  profiles = {
  #    "Brian Ellingsgaard" = {
  #      isDefault = true;
  #      search = {
  #        default = "ddg";
  #        force = true;
  #        order = ["ddg" "google"];
  #        privateDefault = "ddg";
  #      };
  #      settings = {};
  #      # Custom Thunderbird user chrome CSS
  #      userChrome = ''
  #      /* Hide tab bar in Thunderbird */
  #        #tabs-toolbar {
  #          visibility: collapse !important;
  #        }
  #      '';
  #      userContent = ''
  #        /* Hide scrollbar on Thunderbird pages */
  #        *{scrollbar-width:none !important}
  #      '';
  #    };
  #  };
  #};

  programs.git = {
    enable = true;
    settings = {
      push.default = "upstream";
      pull.rebase = true;
      safe.directory = [
        "${winUser}/raylibAPL"
        "${winUser}/raylibAPL/imports/c-header-to-bqn-ffi"
        "${winUser}/temp-c-raylib"
      ];
      user = {
        name = "Brian-ED";
        email = "brianellingsgaard9@gmail.com";
      };
      core.sshCommand = ''ssh -i "${config.xdg.stateHome}/ssh/id_ed25519"'';
    };
    signing.format = "ssh";
  };

  #programs.halloy = {
  #  enable   = true;
  #  package  = pkgs-unstable.halloy; # The halloy package to use. null or package
  #  settings = { # List of available options: https://halloy.chat/configuration.html
  #    tooltips = "all"; # Values: "all", "autocomplete", "none"
  #    themes = { # info: https://halloy.chat/configuration/themes/index.html
  #      dark = "ferra";
  #      light = "ferra-light";
  #    };
  #    "buffer.channel.topic" = {
  #      enabled = true;
  #    };
  #    "servers.liberachat" = {
  #      channels = [
  #        "#halloy"
  #        "#1lab"
  #      ];
  #      nickname = "Brian E";
  #      server = "irc.libera.chat";
  #    };
  #    "servers.soju" = {
  #      port = 6667;
  #      use_tls = false;
  #      nickname = "Brian E";
  #      server = "localhost";
  #      sasl.plain = soju;
  #    };
  #  };
  #};
  programs.npm.settings = {
    prefix = "${config.xdg.cacheHome}/npm";
  };

  programs.vscodium = {
    enable = true;
    package = vscodeCustom;
  };

  programs.anki = {
    enable = true;
    addons = [
      #(pkgs.anki-utils.buildAnkiAddon (finalAttrs: {
      #  pname = "onigiri";
      #  version = "2.0.3-Bento";
      #  src = pkgs.fetchFromGitHub {
      #    owner = "thepeacemonk";
      #    repo = "Onigiri";
      #    rev = "0251d552e38776c22415890bc6ddd3c81e088745";
      #    #sparseCheckout = [ "src/addon" ];
      #    hash = "sha256-aSH1tJm+4cJ7/yItNk7cXhZvFRWx/yqCOImRFk6BjIA=";
      #  };
      #  sourceRoot = "${finalAttrs.src.name}/";
      #}))
    ];
  };

  programs.libreoffice = {
    package = pkgs.libreoffice-qt;
    enable = true;
  };

  # Prevents a hidden home file from being generated
  xresources.path = "${homeDir}/.config/Xresources";

  # Proton-GE from nixpkgs, visible to Steam and to launchers that scan compatibilitytools.d
  xdg.dataFile."Steam/compatibilitytools.d/${pkgs.proton-ge-bin.version}".source =
    pkgs.proton-ge-bin.steamcompattool;

})
]
