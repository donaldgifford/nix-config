{
  config,
  pkgs,
  lib,
  ...
}:

{
  programs.mise = {
    enable = true;
    enableZshIntegration = true;
    enableNushellIntegration = true;

    # Global tools live in config/mise/conf.d/global.toml (symlinked via
    # configs.nix) so renovate can manage version pins via annotations.
    # Settings stay here since they're not version-tracked.
    globalConfig = {
      settings = {
        # config.toml is a read-only Nix store link, so send `mise use -g`
        # writes to the repo-backed fragment instead (mise >= 2026.10.17).
        # Tools already declared elsewhere stay in the file that declares them.
        write_targets.tools = "~/.config/mise/conf.d/global.toml";
        # GitHub token for mise (private aqua registry, release downloads,
        # rate limits), read from the login keychain. If the item is missing,
        # mise falls back to its other token sources. An exported GITHUB_TOKEN
        # or MISE_GITHUB_TOKEN takes priority over this. See START_HERE.md.
        github.credential_command = "security find-generic-password -s mise-aqua-registry -w";
        # Alternative, likely the one for non-Darwin hosts: take the token from
        # gh's own login instead of a PAT. Use it in place of the line above
        # (two definitions of the option here would not evaluate).
        # github.credential_command = ''${lib.getExe config.programs.gh.package} auth token --hostname "''${MISE_CREDENTIAL_HOST:-github.com}"'';
        # Private aqua registry, checked before the registry built into mise
        # (aqua.baked_registry stays on, so public tools resolve as before).
        # It holds first-party tools such as aqua:donaldgifford/boilermate.
        # mise fetches every listed registry before any aqua install, so this
        # depends on the token above: if it stops working, aqua installs fail
        # with a 404 for this registry once its cached copy expires.
        # macOS only, because the keychain token command above is macOS only.
        aqua = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
          registries = [ "https://github.com/donaldgifford/Aqua-Registry" ];
        };
        # Auto-install tools when entering a directory with a mise.toml
        not_found_auto_install = true;
        # Directories to always trust (no confirmation prompt)
        trusted_config_paths = [
          "~/code"
          "~/work"
        ];
        # Load .env files automatically
        env_file = ".env";
        # Use uv for Python venvs (faster than pip)
        python = {
          uv_venv_auto = true;
          # uv_venv_auto = "create|source";
        };
      };
    };
  };
}
