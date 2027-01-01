{
  config,
  ...
}:

{
  imports = [
    # inputs.lazyvim-nix.homeManagerModules.default
    ./common/configs.nix
    ./common/shell.nix
    ./common/atuin.nix
    ./common/git.nix
    ./common/ssh.nix
    ./common/neovim.nix
    ./common/tmux.nix
    ./common/mise.nix
    ./common/packages.nix
    ./common/agents.nix
    ./common/blood.nix
    ./common/fonts.nix
    ./common/onepassword-plugins.nix
    ./common/temporal-oidc.nix
    ./common/ci-status.nix
    ./common/rex.nix
    ./common/exe-dev.nix
  ];

  home.username = "donaldgifford";
  home.homeDirectory = "/Users/donaldgifford";
  home.stateVersion = "25.11";

  programs.home-manager.enable = true;

  # ── Session ─────────────────────────────────────────────────────────────────
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    PAGER = "bat --plain";
    MANPAGER = "sh -c 'col -bx | bat -l man -p'";
    # 1Password SSH agent — macOS path
    SSH_AUTH_SOCK = "$HOME/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock";
    # sops reads my age key from 1Password when it needs it (Touch ID); no
    # key file on disk. See secrets/README.md. Single quotes inside: Home
    # Manager writes this as export VAR="...", so a double quote would end
    # the string and break the rest of hm-session-vars.sh (PATH included).
    SOPS_AGE_KEY_CMD = "op read 'op://Private/sops age key/password'";
    # set to 0 to try remote env
    CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "0";
  };

  # Names this machine in Claude Code's telemetry (resource block, metric
  # labels, events). No spaces in the value. See home/common/claude.nix.
  programs.claude-code.settings.env.OTEL_RESOURCE_ATTRIBUTES = "host.name=donald-mbp";
  programs.codex.settings.otel.resource_attributes."host.name" = "donald-mbp";

  home.sessionPath = [
    "$HOME/.local/bin"
    # "$HOME/go/bin"
    "/opt/homebrew/bin"
  ];

  # ── macOS-specific config ───────────────────────────────────────────────────
  # Add anything darwin-only here that doesn't fit in common/ modules

  # Ghostty config (if using ghostty)
  # xdg.configFile."ghostty/config".source =
  # config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/nix-config/config/ghostty/config";
}
