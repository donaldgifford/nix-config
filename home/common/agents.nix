# Agent CLIs (Claude Code, opencode, Codex), all from the `nixpkgs-agents`
# flake input so flake.lock is the only gate for new versions and all three
# hosts run the same one. Bump with `just plan nixpkgs-agents`, then
# `just bump nixpkgs-agents`. See INV-0010.
{ pkgs, inputs, ... }:

{
  imports = [
    ./claude.nix
    ./codex.nix
    ./opencode.nix
  ];

  # One evaluation of the agents nixpkgs, shared by the three modules.
  # claude-code is unfree.
  _module.args.agentsPkgs = import inputs.nixpkgs-agents {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };
}
