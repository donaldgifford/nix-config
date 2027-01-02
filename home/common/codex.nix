{
  agentsPkgs,
  lib,
  pkgs,
  ...
}:

let
  collector = "https://otel.fartlab.dev";
  otlp = signal: {
    otlp-http = {
      endpoint = "${collector}/v1/${signal}";
      protocol = "binary";
    };
  };
in
{
  # The Codex counterpart of claude.nix, key for key where Codex has an
  # equivalent. The version comes from nixpkgs-agents (flake.lock).
  programs.codex = {
    enable = true;
    package = agentsPkgs.codex;

    # ~/.codex/config.toml stays a writable file: Codex edits it itself
    # (/model, plugin installs, project trust, hook approvals) and so does the
    # ChatGPT desktop app on the Mac. On every switch the keys below are
    # merged in and win; keys not listed here are left as the host has them.
    # Removing a key here does not remove it from the file.
    mutableSettings = true;

    # Not declared here:
    #   hooks — ~/.codex/hooks.json is written by `rex skill setup` (once per
    #           host), and plugins bring their own
    #   approvals and sandbox — Codex's defaults
    settings = {
      model = "gpt-6.3-astra";
      model_reasoning_effort = "medium";

      # Versions come from flake.lock; no update prompt at startup.
      check_for_update_on_startup = false;

      # Same collector as Claude Code, which holds the Langfuse key. No auth
      # header from this side. otel.resource_attributes (host.name) is set per
      # host: home/darwin.nix and home/hosts/<host>.nix.
      otel = {
        exporter = otlp "logs";
        trace_exporter = otlp "traces";
        metrics_exporter = otlp "metrics";
        log_user_prompt = true;
        log_agent_responses = true;
      };

      tui = {
        vim_mode_default = true;
        # Built-in items only; the nearest match to the Claude status line
        # (config/claude/statusline-command.sh). A list is replaced whole on
        # each switch, so a /statusline change on a host does not last.
        status_line = [
          "model-with-reasoning"
          "current-dir"
          "git-branch"
          "context-used"
          "five-hour-limit"
          "weekly-limit"
        ];
      };

      # The merge is per marketplace and per plugin: entries a host has beyond
      # these survive (the desktop app's bundled ones on the Mac). A host that
      # has never fetched one of these marketplaces needs
      # `codex plugin marketplace upgrade` once; until then `codex plugin list`
      # fails on the missing snapshot.
      marketplaces = {
        donaldgifford-claude-skills = {
          source_type = "git";
          source = "https://github.com/donaldgifford/claude-skills.git";
        };
        docz = {
          source_type = "git";
          source = "https://github.com/donaldgifford/docz.git";
        };
      };
      plugins = {
        "docz@docz".enabled = true;
        "donald-loop@donaldgifford-claude-skills".enabled = true;
        "git-workflow@donaldgifford-claude-skills".enabled = true;
        "go-development@donaldgifford-claude-skills".enabled = true;
        "justfile@donaldgifford-claude-skills".enabled = true;
      };
    };

    # ~/.codex/rules/rex.rules. The same four read-only or cosmetic rex
    # commands claude.nix allows: the Rex session hook asks for them at the
    # start of every session. The match lines are checked when Codex loads
    # the file.
    rules.rex = ''
      prefix_rule(
          pattern = ["rex", ["whoami", "hosts"]],
          decision = "allow",
          justification = "read-only rex queries",
          match = ["rex whoami --json", "rex hosts"],
          not_match = ["rex run ls"],
      )

      prefix_rule(
          pattern = ["rex", "session", "rename"],
          decision = "allow",
          justification = "renames this Rex session",
          match = ["rex session rename fix-login"],
          not_match = ["rex session kill"],
      )

      prefix_rule(
          pattern = ["rex", "skill", "show"],
          decision = "allow",
          justification = "prints the rex guide",
          match = ["rex skill show"],
          not_match = ["rex skill setup"],
      )
    '';
  };

  # Codex's Linux sandbox runs commands under bubblewrap. Without `bwrap` on
  # PATH it warns at startup and falls back to a copy bundled in the binary.
  home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.bubblewrap ];
}
