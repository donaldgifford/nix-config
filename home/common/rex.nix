{
  lib,
  pkgs,
  inputs,
  ...
}:

let
  # Amber, a plugin manager for Rex: the `amber` command (Go) plus the Lua
  # library that init.lua loads. Built from the tag-pinned `amber-rex` flake
  # input, so flake.lock gates its version. $out/share/amber-rex has the
  # layout Amber's own installer makes: amber.lua, amber/, types/, bin/amber.
  # The version is the input's tag, read from flake.lock, so `just retag
  # amber-rex vX.Y.Z` moves both. A new tag usually needs a new vendorHash:
  # the failed build prints it.
  amberTag = (lib.importJSON ../../flake.lock).nodes.amber-rex.original.ref;
  amberVersion = lib.removePrefix "v" amberTag;
  amber = pkgs.buildGo127Module {
    pname = "amber-rex";
    version = amberVersion;
    src = inputs.amber-rex;
    modRoot = "cli";
    subPackages = [ "cmd/amber" ];
    vendorHash = "sha256-kz01/QMcTm3gMgGvYFzMoBiUSE0TZ46V9ddwfVodTpM=";
    ldflags = [
      "-s"
      "-w"
      "-X github.com/rawnly/amber/cli/internal/cli.Version=${amberTag}"
    ];
    postInstall = ''
      lib=$out/share/amber-rex
      mkdir -p $lib/bin
      cp -r ../amber.lua ../amber ../types $lib/
      ln -s $out/bin/amber $lib/bin/amber
    '';
    meta = {
      description = "Plugin manager for the Rex terminal multiplexer";
      homepage = "https://github.com/rawnly/amber";
      license = lib.licenses.asl20;
      mainProgram = "amber";
    };
  };
in
{
  # `amber` on PATH, and the library at the path Amber's installer uses, so
  # config/rex/init.lua can dofile ~/.local/share/rex/amber/amber.lua on
  # every host. Plugins are cloned to ~/.local/share/rex/plugins by `amber
  # install`; their commits are locked in config/rex/amber-lock.json.
  home.packages = [ amber ];
  xdg.dataFile."rex/amber".source = "${amber}/share/amber-rex";

  # Rex (agentic terminal multiplexer) prepends its server's bin dir to PATH
  # and exports REX_BIN_DIR, but our zshrc then rebuilds PATH (krew, mise),
  # dropping `rex`. Re-prepend it last so the CLI matching the running server
  # wins. Order 2000 lands after HM's mkAfter (1500) hooks — starship, mise,
  # direnv. Not via home.sessionPath: outside Rex the var is empty and would
  # add a blank PATH entry. https://www.superlogical.com/rex/docs/automate/cli#path
  programs.zsh.initContent = lib.mkOrder 2000 ''
    # ── Rex CLI ───────────────────────────────────────────────────────────
    if [ -n "$REX_BIN_DIR" ]; then
      export PATH="$REX_BIN_DIR:$PATH"
    fi
    # Rex renders OSC 8 hyperlinks, but supports-hyperlinks-style detection
    # (Claude Code's PR links, etc.) only allowlists known TERM_PROGRAMs and
    # "rex" isn't one, so links fall back to plain underlined text.
    if [ "$TERM_PROGRAM" = rex ]; then
      export FORCE_HYPERLINK=1
    fi
  '';
}
