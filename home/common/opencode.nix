{ agentsPkgs, ... }:

{
  programs.opencode = {
    enable = true;
    package = agentsPkgs.opencode;

    # Written to ~/.config/opencode/opencode.json as a read-only store link
    # (Home Manager adds `$schema`). opencode owns the rest of that directory:
    # cli.json (V2 terminal settings: theme, keybinds, TUI plugins; opencode
    # and `herdr integration install opencode` both write it), plugin
    # node_modules and package.json.
    # See what V2 actually loads:  opencode debug config
    settings = {
      # V2 runs no language servers (an `lsp` block is accepted and ignored).
      # V1 plugins do not load on V2 ("Plugin must export a default ..." in
      # the log at startup). Both of these are V1-only until ported to
      # @opencode/plugin:
      #   "opencode-claude-code-bridge@0.2.1"    — upstream has no V2 release
      #   "@donaldgifford/opencode-donald-loop"  — ours, donaldgifford/claude-skills
      plugins = [ ];
    };
  };
}
