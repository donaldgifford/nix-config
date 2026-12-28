{
  config,
  pkgs,
  lib,
  ...
}:

let
  # TEMPORARY: mise's official release binary on Apple Silicon, in place of
  # the nixpkgs build. nixpkgs builds mise with native-tls, which on macOS is
  # Secure Transport and stops at TLS 1.2. sigstore's TUF server now needs
  # TLS 1.3, so every cosign / attestation check failed (jdx/mise#16409).
  # Fixed in mise 2026.12.2; nixpkgs was still on 2026.11.6 on 2026-12-09.
  # Delete this and the `package` line below once nixpkgs has >= 2026.12.2.
  # Linux is not affected (its native-tls is OpenSSL).
  # Bump: change version, then take the hash from
  #   nix store prefetch-file <url>
  # and compare it with SHASUMS256.txt on the release page.
  miseRelease = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "mise";
    version = "2026.12.5";
    src = pkgs.fetchurl {
      url = "https://github.com/jdx/mise/releases/download/v${finalAttrs.version}/mise-v${finalAttrs.version}-macos-arm64.tar.gz";
      hash = "sha256-nO9E/p6llBpjdOGJzs/IBcABfd+HH+oTi7Dm9ljjl4o=";
    };
    sourceRoot = "mise";
    # Leave the binary alone: stripping would break its code signature.
    dontFixup = true;
    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin $out/lib/mise $out/share/man/man1
      # Shell completions come from the nixpkgs package; the release archive
      # has none. They call `mise usage` at run time, so they follow the binary.
      cp -r ${pkgs.mise}/share/. $out/share/
      chmod -R u+w $out/share
      install -m755 bin/mise $out/bin/mise
      install -m644 man/man1/mise.1 $out/share/man/man1/mise.1
      rm -f $out/share/man/man1/mise.1.gz
      # As nixpkgs does: `mise self-update` must not replace a store path.
      touch $out/lib/mise/.disable-self-update
      runHook postInstall
    '';
    doInstallCheck = true;
    installCheckPhase = ''
      HOME=$TMPDIR $out/bin/mise --version | grep -F ${finalAttrs.version}
    '';
    meta = {
      inherit (pkgs.mise.meta) description homepage license;
      mainProgram = "mise";
      platforms = [ "aarch64-darwin" ];
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  });
in
{
  programs.mise = {
    enable = true;
    package = lib.mkIf (pkgs.stdenv.hostPlatform.system == "aarch64-darwin") miseRelease;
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
        # On Linux (the Beelink) there is no Keychain: take gh's own login
        # token instead, after a one-time `gh auth login` on the machine. Its
        # `repo` scope reads the private registry below.
        github.credential_command =
          if pkgs.stdenv.hostPlatform.isDarwin then
            "security find-generic-password -s mise-aqua-registry -w"
          else
            ''${lib.getExe config.programs.gh.package} auth token --hostname "''${MISE_CREDENTIAL_HOST:-github.com}"'';
        # Private aqua registry, checked before the registry built into mise
        # (aqua.baked_registry stays on, so public tools resolve as before).
        # It holds first-party tools such as aqua:donaldgifford/boilermate.
        # mise fetches every listed registry before any aqua install, so this
        # depends on the token above: if it stops working, aqua installs fail
        # with a 404 for this registry once its cached copy expires.
        aqua.registries = [ "https://github.com/donaldgifford/Aqua-Registry" ];
        # Prebuilt node/python, not compiled from source. mise defaults this
        # to true on NixOS (deprecated default, warns on every install), which
        # made node's build fail for want of a python. The Beelink runs the
        # prebuilt binaries through nix-ld (hosts/beelink/configuration.nix).
        # Already the default on macOS.
        all_compile = false;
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

  # mise keeps its copy of the private aqua registry for a long time (15 days
  # seen on the Beelink) and has no setting to shorten that. A tool added to the registry since the last fetch
  # then fails to install with "no aqua-registry found" (bros on the Beelink
  # and the workstation, 2026-12-28). Drop the copy on each switch; mise
  # fetches it again on the next aqua install. Only this directory: the rest
  # of the cache (version lists, API responses) is worth keeping.
  # Without the copy there is no fallback, so a broken GitHub token shows up
  # as a failed aqua install straight after a switch instead of weeks later.
  home.activation.miseRegistryCache =
    let
      cacheDir =
        if pkgs.stdenv.hostPlatform.isDarwin then
          "${config.home.homeDirectory}/Library/Caches/mise"
        else
          "${config.xdg.cacheHome}/mise";
    in
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run rm -rf ${lib.escapeShellArg "${cacheDir}/aqua-registry"}
    '';
}
