{
  config,
  lib,
  pkgs,
  osConfig,
  agentsPkgs,
  ...
}:

let
  # secrets/claude.json, decrypted by sops-nix (hosts/common/claude-secrets.nix):
  #   autoMode    — the auto mode rules, with @HOME@ for the home directory
  secret = osConfig.sops.secrets.claude-settings.path;
  jq = lib.getExe pkgs.jq;
in
{
  # The packaging comes from nixpkgs-agents, the version from
  # claude-code-manifest.json: Anthropic's own release manifest (version plus
  # a checksum per platform), which the nixpkgs package accepts in place of
  # its bundled one. nixpkgs-unstable can trail a release by a week or more;
  # this way a new version is one reviewed file change: `just bump-claude`.
  # The wrapper disables the self-updater, so that file is the only gate.
  programs.claude-code = {
    enable = true;
    package = agentsPkgs.claude-code.override {
      manifest = lib.importJSON ./claude-code-manifest.json;
    };

    # ~/.claude/settings.json stays a writable file: Claude Code edits it
    # itself (/model, /effort, plugin enables). On every switch the keys below
    # are merged in and win; keys not listed here are left as the host has
    # them. Removing a key here does not remove it from the file. See INV-0010.
    mutableSettings = true;

    # Not declared here:
    #   autoMode — private, from secrets/claude.json (claudeSopsSettings below)
    #   hooks    — installed by `rex skill setup` (run once per host)
    settings = {
      # No auth header from this side: every signal goes to the homelab
      # collector, which holds the Langfuse key and copies traces there and to
      # Tempo. It only does so for service.name "claude-code", the default.
      env = {
        # Versions come from flake.lock. The nix wrapper already sets this for
        # its own binary; here it also reaches any native copy still on a
        # host, which otherwise updates itself and relinks ~/.local/bin/claude.
        DISABLE_AUTOUPDATER = "1";
        CLAUDE_CODE_AUTO_COMPACT_WINDOW = "400000";
        CLAUDE_CODE_ENABLE_TELEMETRY = "1";
        CLAUDE_CODE_ENHANCED_TELEMETRY_BETA = "1";
        OTEL_EXPORTER_OTLP_ENDPOINT = "https://otel.fartlab.dev";
        OTEL_EXPORTER_OTLP_PROTOCOL = "http/protobuf";
        OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE = "cumulative";
        OTEL_EXPORTER_OTLP_TRACES_ENDPOINT = "https://otel.fartlab.dev/v1/traces";
        OTEL_EXPORTER_OTLP_TRACES_PROTOCOL = "http/protobuf";
        OTEL_METRICS_EXPORTER = "otlp";
        OTEL_METRICS_INCLUDE_VERSION = "true";
        OTEL_METRICS_INCLUDE_REPOSITORY = "true";
        OTEL_METRICS_INCLUDE_ENTRYPOINT = "true";
        OTEL_METRICS_INCLUDE_SESSION_ID = "true";
        OTEL_METRIC_EXPORT_INTERVAL = "10000";
        OTEL_LOGS_EXPORTER = "otlp";
        OTEL_LOGS_EXPORT_INTERVAL = "10000";
        OTEL_LOG_TOOL_CONTENT = "1";
        OTEL_LOG_TOOL_DETAILS = "1";
        OTEL_LOG_USER_PROMPTS = "1";
        OTEL_LOG_ASSISTANT_RESPONSES = "1";
        OTEL_TRACES_EXPORTER = "otlp";
        OTEL_TRACES_EXPORT_INTERVAL = "10000";
        # OTEL_RESOURCE_ATTRIBUTES (host.name) is set per host: home/darwin.nix
        # and home/hosts/<host>.nix.
      };
      effortLevel = "medium";
      cleanupPeriodDays = 90;
      # The merge is per plugin: an entry a host has beyond these survives.
      # Enabling here does not install; a host missing a plugin still needs
      # `/plugin install` once (see INV-0010 open questions).
      alwaysThinkingEnabled = true;
      editorMode = "vim";
      enabledPlugins = {
        "1password@1password" = true;
        "cc-plugin-telemetry@builtin" = false;
        "docker@donaldgifford-claude-skills" = true;
        "docz-review@donaldgifford-claude-skills" = true;
        "docz@donaldgifford-claude-skills" = true;
        "donald-loop@donaldgifford-claude-skills" = true;
        "git-cliff@donaldgifford-claude-skills" = true;
        "git-workflow@donaldgifford-claude-skills" = true;
        "go-development@donaldgifford-claude-skills" = true;
        "gopls-lsp@claude-plugins-official" = true;
        "grug-brain@donaldgifford-claude-skills" = true;
        "helm@donaldgifford-claude-skills" = true;
        "hugo@donaldgifford-claude-skills" = true;
        "infrastructure-as-code@donaldgifford-claude-skills" = true;
        "javascript-typescript@donaldgifford-claude-skills" = true;
        "justfile@donaldgifford-claude-skills" = true;
        "kubebuilder@donaldgifford-claude-skills" = true;
        "kubernetes-operations@donaldgifford-claude-skills" = true;
        "libtftest@donaldgifford-claude-skills" = true;
        "makefiles@donaldgifford-claude-skills" = true;
        "mise@donaldgifford-claude-skills" = true;
        "project-memory@donaldgifford-claude-skills" = true;
        "python-development@donaldgifford-claude-skills" = true;
        "ralph-loop@claude-plugins-official" = true;
        "renovate@donaldgifford-claude-skills" = true;
        "rust-analyzer-lsp@claude-plugins-official" = true;
        "rust-development@donaldgifford-claude-skills" = true;
        "settings-audit@donaldgifford-claude-skills" = true;
        "shell-scripting@donaldgifford-claude-skills" = true;
        "skill-creator@donaldgifford-claude-skills" = true;
        "skill-scanner@donaldgifford-claude-skills" = false;
        "systems-programming@donaldgifford-claude-skills" = true;
        "todo-comments@donaldgifford-claude-skills" = true;
        "typesafe@typesafe-ai" = true;
        "typescript-lsp@claude-plugins-official" = true;
        "typescript-native-lsp@anthropic-plugin-directory" = true;
      };
      extraKnownMarketplaces = {
        "1password" = {
          source = {
            repo = "1Password/1password-claude-plugin";
            source = "github";
          };
        };
        docz = {
          autoUpdate = true;
          source = {
            repo = "donaldgifford/docz";
            source = "github";
          };
        };
        donaldgifford-claude-skills = {
          autoUpdate = true;
          source = {
            source = "git";
            url = "git@github.com:donaldgifford/claude-skills.git";
          };
        };
        typesafe-ai = {
          source = {
            repo = "typesafe-ai/skills";
            source = "github";
          };
        };
      };
      idleCompaction = false;
      model = "fable";
      modelSettings = {
        claude-fable-5-1 = {
          effortLevel = "high";
        };
        claude-opus-5 = {
          effortLevel = "high";
        };
        claude-opus-5-5 = {
          effortLevel = "medium";
        };
      };
      # Read-only or cosmetic rex commands that every session runs on start
      # (the Rex session hook asks for them), allowed without a prompt.
      # Unlike enabledPlugins, a list is replaced whole on each switch: an
      # "always allow" saved to user settings on a host is lost unless it is
      # added here too.
      permissions.allow = [
        "Bash(rex session rename:*)"
        "Bash(rex whoami:*)"
        "Bash(rex hosts:*)"
        "Bash(rex skill show:*)"
      ];
      statusLine = {
        command = "bash ~/.claude/statusline-command.sh";
        type = "command";
      };
      switchModelsOnFlag = false;
      syncClaudeAiPlugins = false;
      syncClaudeAiSkills = false;
      tui = "fullscreen";
    };
  };

  # Status line script, linked out of the store so edits are live. Claude
  # Code's settings.json (which points at it) stays unmanaged. `force`
  # replaces the plain file that predates this link.
  home.file.".claude/statusline-command.sh" = {
    source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/code/nix-config/config/claude/statusline-command.sh";
    force = true;
  };

  # After Home Manager has merged the declared settings: take autoMode from the
  # decrypted secret, and drop keys that must not stay in the file (the merge
  # above can add and replace keys but never removes one). If the secret is
  # not readable, change nothing, so the old static header keeps working.
  # Plain bash, no Home Manager helpers: hosts/macbook/darwin.nix runs this
  # text again on its own.
  home.activation.claudeSopsSettings = lib.hm.dag.entryAfter [ "claudeCodeSettings" ] ''
    settings="$HOME/.claude/settings.json"
    if [ -n "''${DRY_RUN:-}" ]; then
      echo "claude: would merge ${secret} into $settings"
    elif [ -r ${secret} ] && [ -f "$settings" ]; then
      tmp=$(mktemp "$settings.XXXXXX")
      if ${jq} --slurpfile secret ${secret} --arg home "$HOME" '
        .autoMode = ($secret[0].autoMode | walk(if type == "string" then gsub("@HOME@"; $home) else . end))
        | del(.env.OTEL_EXPORTER_OTLP_TRACES_HEADERS, .otelHeadersHelper, .agentPushNotifEnabled)
      ' "$settings" > "$tmp"; then
        chmod 600 "$tmp" && mv "$tmp" "$settings"
      else
        rm -f "$tmp"
        echo "claude: could not merge ${secret}; $settings left as it was" >&2
      fi
    else
      echo "claude: ${secret} not readable; $settings left as it was" >&2
    fi
  '';

  home.activation.yaziPackages = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if command -v ya &> /dev/null; then
      ya pkg install || echo "⚠ Failed to install yazi packages"
    fi
  '';
}
