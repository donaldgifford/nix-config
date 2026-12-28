{
  config,
  pkgs,
  lib,
  ...
}:

let
  dotfiles = "${config.home.homeDirectory}/code/nix-config/config";
  link = path: config.lib.file.mkOutOfStoreSymlink "${dotfiles}/${path}";

in
{
  xdg.configFile = {
    "ghostty/config".source = link "ghostty/config";
    "sesh/sesh.toml".source = link "sesh/sesh.toml";
    # eza theme comes from EZA_CONFIG_DIR → config/themes/<name>/eza/theme.yml
    # (repo config/eza/*.yml are reference copies, not linked)
    "btop/btop.conf".source = link "btop/btop.conf";
    "btop/themes/tokyo-night.theme".source = link "btop/themes/tokyo-night.theme";
    "bat/config".source = link "bat/config";
    "bat/themes/tokyonight/Enki-Tokyo-Night.tmTheme".source =
      link "bat/themes/tokyonight/Enki-Tokyo-Night.tmTheme";
    "yazi/theme.toml".source = link "yazi/theme.toml";
    "yazi/yazi.toml".source = link "yazi/yazi.toml";
    "yazi/package.toml".source = link "yazi/package.toml";
    "starship.toml".source = link "starship/starship.toml";
    # Path shortener shared by the prompt and the Claude status line
    "starship/short-path.sh".source = link "starship/short-path.sh";
    "lazygit/config.yml".source = link "lazygit/config.yml";
    # "gh-dash/config.yml".source = link "gh-dash/config.yml";
    # "gh/config.yml".source = link "gh/config.yml";
    "nvim".source = link "nvim";
    "diffnav/config.yml".source = link "diffnav/config.yml";
    "1Password/ssh/agent.toml".source = link "1Password/ssh/agent.toml";
    "mise/conf.d/global.toml".source = link "mise/conf.d/global.toml";
    # mddog reads its theme from themes/current/mddog.css (see the switcher)
    "mddog/config.toml".source = link "mddog/config.toml";
    # Theme switcher: whole dir (per-theme assets + `current` symlink live here)
    "themes".source = link "themes";
    "ghostty/themes".source = link "ghostty/themes";
    "bat/themes/warm-burnout/Warm Burnout Dark.tmTheme".source =
      link "bat/themes/warm-burnout/Warm Burnout Dark.tmTheme";
    "hunk/config.toml".source = link "hunk/config.toml";
    "herdr/config.toml".source = link "herdr/config.toml";
    "herdr/scripts/agent-picker.sh".source = link "herdr/scripts/agent-picker.sh";
    "rex/init.lua".source = link "rex/init.lua";
    "rex/agents.lua".source = link "rex/agents.lua"; # block plugin module (DESIGN-0005)
    # Nushell: HM owns config.nu/env.nu (on macOS they live under
    # ~/Library/Application Support/nushell); modules + overlays are ours and
    # are picked up via NU_LIB_DIRS in shell.nix. Subdir links, not the whole
    # dir, so this coexists with HM's own files on Linux (~/.config/nushell).
    "nushell/modules".source = link "nushell/modules";
    "nushell/overlays".source = link "nushell/overlays";
  };

  # bat compiles the themes linked above into ~/.cache/bat, and refuses a
  # cache built by another bat version (every `cat` then prints an error).
  # Rebuild it on each switch so a bat upgrade or a new theme just works.
  home.activation.batCache = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run ${lib.getExe pkgs.bat} cache --build >/dev/null \
      || echo "bat: could not rebuild the theme cache; run: bat cache --build"
  '';
}
