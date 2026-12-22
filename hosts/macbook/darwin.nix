{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [ (import ../common/claude-secrets.nix { user = "donaldgifford"; }) ];

  # ── Nix ─────────────────────────────────────────────────────────────────────
  # If using Determinate Nix: set to false (Determinate manages the daemon)
  # If using upstream Nix: set to true and configure nix.settings below
  nix.enable = false;

  # If using upstream Nix, uncomment these:
  # nix.settings = {
  #   experimental-features = [ "nix-command" "flakes" ];
  #   trusted-users = [ "@admin" "donald" ];
  # };
  # nix.gc = {
  #   automatic = true;
  #   interval = { Weekday = 0; Hour = 2; Minute = 0; };
  #   options = "--delete-older-than 30d";
  # };

  # ── Primary user (required for system.defaults, homebrew, etc.) ─────────────
  system.primaryUser = "donaldgifford";

  # ── Secrets (sops-nix) ──────────────────────────────────────────────────────
  # Same scheme as the NixOS hosts: decrypted at activation with an age key
  # derived from this Mac's SSH host key (recipient `macbook` in .sops.yaml).
  # Activation already runs as root, so no 1Password prompt and no key file.
  sops = {
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    gnupg.sshKeyPaths = [ ];
  };

  # On nix-darwin sops installs its secrets after Home Manager has activated,
  # so the Home Manager step that merges secrets/claude.json into
  # ~/.claude/settings.json sees the previous switch's secret (or none, the
  # first time). Run the same step once more at the very end.
  system.activationScripts.postActivation.text = lib.mkOrder 2000 ''
    sudo -u ${config.system.primaryUser} --set-home ${
      pkgs.writeShellScript "claude-sops-settings"
        config.home-manager.users.${config.system.primaryUser}.home.activation.claudeSopsSettings.data
    }
  '';

  # ── System packages (available to all users) ────────────────────────────────
  environment.systemPackages = with pkgs; [
    vim
    git
    curl
    wget
  ];

  # ── Shell ───────────────────────────────────────────────────────────────────
  # Create /etc/zshrc that loads the nix-darwin environment
  programs.zsh.enable = true;

  # ── Security ────────────────────────────────────────────────────────────────
  # TouchID for sudo — huge QoL, persists across reboots
  security.pam.services.sudo_local.touchIdAuth = true;

  # ── Fonts ─────────────────────────────────────────────────────────────────────
  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    nerd-fonts.jetbrains-mono
  ];

  # ── Homebrew ────────────────────────────────────────────────────────────────
  # nix-darwin will install Homebrew if not already present
  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = true;
      cleanup = "zap"; # remove anything not declared here
      upgrade = true;
      # Homebrew 6 turned `--cleanup` into ask-mode (prompts, exits 1 when
      # unanswered) — --force-cleanup restores the old unattended behavior
      extraFlags = [ "--force-cleanup" ];
    };

    # Homebrew 6 makes the Brewfile the source of truth for tap trust:
    # `brew bundle cleanup` (run every activation) REPLACES the trust store
    # with exactly the `trusted:` entries declared here — so manual
    # `brew trust` never survives an activation. nix-darwin's `taps` option
    # doesn't support `trusted:` yet, so declare them via extraConfig.
    extraConfig = ''
      tap "authzed/tap", trusted: true
    '';

    # CLI tools that work better via brew on macOS (prefer nix when possible)
    brews = [
      "mas" # Mac App Store CLI (needed for masApps below)
      "rsync" # newer than macOS-shipped rsync 2.6.9
      "git-filter-repo" # git filter repo
      "poppler" # pdf renderer
      "pngquant" # https://pngquant.org/
      # C library for CMake builds: mise can't install libraries, and CMake
      # finds /opt/homebrew on its own. cmake/ninja come from each project's mise.
      "libuv"
    ];

    # GUI applications
    casks = [
      # ── Core ──
      "1password"
      "1password-cli"
      "obsidian"

      # ── Dev ──
      "docker-desktop" # Docker Desktop
      "authzed/tap/spicedb" # SpiceDB — cask in their tap; provides the schema LSP

      # ── Browsers ──
      "firefox" # or "google-chrome", "firefox"
      "google-chrome"

      # ── Communication ──
      "discord"
      "tableplus"

      # ── Utilities ──
      "raycast" # spotlight replacement
      "tailscale-app"
      "gpg-suite-no-mail"
      "wireshark-app"
      "istat-menus"
      "bartender"
      "rectangle"
      "cleanshot"
      "backblaze"
      "ivpn"
      "protonvpn"
      "little-snitch@5"
      "vlc" # media player
      "etcher" # usb flashing (balenaEtcher; cask renamed from balenaetcher 2026-12-09)
    ];

    # Mac App Store apps — requires being signed into the App Store first
    # Find IDs: mas search <name> or from the App Store URL
    masApps = {
      "Amphetamine" = 937984704;
      "Pixelmator Pro" = 1289583905;
      "Fantastical" = 975937182;
      "Monodraw" = 920404675;
      "Transmit 5" = 1436522307;
      "Pastebot" = 1179623856;
      "Microsoft Word" = 462054704;
      "Microsoft Excel" = 462058435;
      "Microsoft PowerPoint" = 462062816;

      # TODO: installed by default on macOS but we don't use them.
      # Commented out — leaving them declared here so we know they exist.
      # "GarageBand" = 682658836;
      # "iMovie" = 408981434;
      # "Keynote" = 409183694;
      # "Numbers" = 409203825;
      # "Pages" = 409201541;

      # "Xcode"     = 497799835;
      # "Tailscale" = 1475387142;
      # "Wireguard" = 1451685025;
    };
  };

  # ── macOS System Defaults ───────────────────────────────────────────────────
  system.defaults = {
    # Global
    NSGlobalDomain = {
      AppleShowAllExtensions = true;
      AppleInterfaceStyle = "Dark";
      AppleInterfaceStyleSwitchesAutomatically = false;

      # Fast key repeat
      KeyRepeat = 2;
      InitialKeyRepeat = 20;
      ApplePressAndHoldEnabled = false;
      # InitialKeyRepeat = 25;

      # Expand save/print panels by default
      NSNavPanelExpandedStateForSaveMode = true;
      NSNavPanelExpandedStateForSaveMode2 = true;
      PMPrintingExpandedStateForPrint = true;
      PMPrintingExpandedStateForPrint2 = true;

      # Disable auto-correct annoyances
      NSAutomaticCapitalizationEnabled = false;
      NSAutomaticDashSubstitutionEnabled = false;
      NSAutomaticPeriodSubstitutionEnabled = false;
      NSAutomaticQuoteSubstitutionEnabled = false;
      NSAutomaticSpellingCorrectionEnabled = false;
    };

    # Dock
    dock = {
      autohide = true;
      show-recents = false;
      mru-spaces = false; # don't rearrange spaces by recent use
      minimize-to-application = true;
      tilesize = 48;
    };

    # Finder
    finder = {
      AppleShowAllExtensions = true;
      FXPreferredViewStyle = "Nlsv"; # list view
      ShowPathbar = true;
      ShowStatusBar = true;
      _FXShowPosixPathInTitle = true;
      FXEnableExtensionChangeWarning = false;
    };

    # Trackpad
    trackpad = {
      Clicking = true; # tap to click
      TrackpadThreeFingerDrag = true;
    };

    # Login window
    loginwindow = {
      GuestEnabled = false;
    };

    # Screensaver
    screensaver = {
      askForPassword = true;
      askForPasswordDelay = 0;
    };

    # Custom defaults (anything not covered above)
    CustomUserPreferences = {
      # Disable the "Are you sure you want to open this application?" dialog
      "com.apple.LaunchServices" = {
        LSQuarantine = false;
      };

      # Rex app settings (Settings UI). Keybindings/actions live in
      # config/rex/init.lua; Workspace.darkThemeID is owned by `theme`
      # (config/themes/theme-switch.sh), so it's deliberately absent.
      # Written on activation: restart Rex to see them, and note that UI
      # changes not mirrored here are reverted on the next switch.
      "com.superlogical.rex" = {
        # Interface
        "Workspace.tabStyle" = "vertical";
        "Workspace.sidebarPosition" = "left";
        "Workspace.sidebarCollapsed" = false;
        # Activity: the sidebar lists tabs whose programs report a status
        # (agents, via OSC 7501), most urgent first. cmd+. toggles it.
        "Workspace.sidebarShowsActivity" = true;
        "Workspace.paneDensity" = "compact";
        "Workspace.showsActivePaneBorder" = true;
        # Named terminal colour, drawn from the theme: yellow is warm burnout's amber.
        "Workspace.activePaneBorderColor" = "yellow";
        "Workspace.inactivePaneFadeMode" = "both";
        # which-key style list of the next keys after a prefix such as ctrl+b
        # (config/rex/init.lua, "Leader keys").
        "Workspace.showsKeySequenceHints" = true;
        "Workspace.usesStandardInactiveWindowPaneStyles" = true;
        "Workspace.tabIconColorMode" = "activePanes";
        "Workspace.tabIconCount" = 3;
        "Workspace.tabIconTintMode" = "off";
        "Workspace.shellIconTheme" = "default";
        "Workspace.focusFollowsMouse" = true;
        "Workspace.activityGrouping" = "priority";

        # Notifications > Program Activity (INV-0008): how Rex signals an
        # agent that waits, fails or finishes. The per-state choices
        # (which of these each state uses, and its sound) live in
        # Workspace.programActivityStatusPreferences, a JSON data blob that
        # can't be written from here, so set those in Settings.
        "Workspace.showsProgramStatusInTabs" = true;
        "Workspace.showsProgramActivityNotifications" = true;
        "Workspace.showsProgramActivityDockBadge" = true;
        "Workspace.playsProgramActivitySounds" = true;

        # Terminal
        "Workspace.terminalFontName" = "BerkeleyMono Nerd Font";
        "Workspace.terminalFontStyle" = "SemiCondensed";
        "Workspace.terminalFontPointSize" = 16;
        "Workspace.terminalFontSmoothing" = false;
        "Workspace.terminalCopyOnSelect" = true;
        # Off: forcing ignores programs' cursor-shape requests (DECSCUSR),
        # which kills zsh-vi-mode's beam/block and nvim's mode cursors.
        "Workspace.terminalCursorStyleForced" = false;
        "Workspace.terminalSelectionForeground" = "theme";
        "Workspace.terminalSmoothScrolling" = true;
        # Off ("Force theme palette for text"): remaps programs' own colors to
        # the theme palette and adjusts low contrast, which mangles nvim's
        # truecolor (neo-tree name fade, highlight backgrounds).
        "Workspace.terminalUseThemePalette" = false;

        # Server / integrations
        # Settings > Remote Hosts > SSH agent: ssh:// hosts (the exe.dev VMs)
        # take their keys from the 1Password agent, not the macOS one.
        "Workspace.sshAgentChoice" = "1password";
        "rex.client.remoteControl" = true; # theme-switch.sh needs `rex do`
        "rex.server.tailnet-enabled" = true;
        "rex.server.automatic-restart-enabled" = true;
        "rex.agents.names-sessions" = true;
        "rex.developer-mode-enabled" = true;
        "RexAppUpdateChannel" = "preview";
      };
    };
  };

  # ── Keyboard ────────────────────────────────────────────────────────────────
  system.keyboard = {
    enableKeyMapping = true;
    remapCapsLockToEscape = true; # useful for vim/neovim
  };

  # ── Platform ────────────────────────────────────────────────────────────────
  nixpkgs.hostPlatform = "aarch64-darwin";

  # Allow unfree packages (1password, vscode, slack, etc.)
  nixpkgs.config.allowUnfree = true;

  # ── User ────────────────────────────────────────────────────────────────────
  users.users.donaldgifford = {
    name = "donaldgifford";
    home = "/Users/donaldgifford";
  };

  # ── Backwards compat ────────────────────────────────────────────────────────
  # Don't change without reading: darwin-rebuild changelog
  system.stateVersion = 4;
}
