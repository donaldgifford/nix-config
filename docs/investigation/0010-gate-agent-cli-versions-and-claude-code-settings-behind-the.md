---
id: INV-0010
title: "Gate agent CLI versions and Claude Code settings behind the flake lock"
status: Open
author: Donald Gifford
created: 2026-12-21
---

<!-- markdownlint-disable-file MD025 MD041 -->

# INV-0010: Gate agent CLI versions and Claude Code settings behind the flake lock

<!--toc:start-->
<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
- [Question](#question)
- [Hypothesis](#hypothesis)
- [Context](#context)
- [Approach](#approach)
- [Environment](#environment)
- [Findings](#findings)
  - [Versions](#versions)
  - [Packaging](#packaging)
  - [What is installed today](#what-is-installed-today)
  - [Settings and plugins through Home Manager](#settings-and-plugins-through-home-manager)
- [Conclusion](#conclusion)
- [Recommendation](#recommendation)
  - [Open questions](#open-questions)
- [References](#references)
<!-- markdownlint-restore -->
<!--toc:end-->

<!--docz:question:start-->
## Question

Can `flake.lock` be the only gate for new versions of the agent CLIs (Claude
Code, opencode, Codex) on all three hosts, replacing the native installer,
Homebrew and curl+sh installs? And can the same move bring Claude Code's
`~/.claude/settings.json` and plugins under the flake, so they match on every
host?

<!--docz:question:end-->

<!--docz:hypothesis:start-->
## Hypothesis

Yes for the binaries: nixpkgs packages all three, and a dedicated nixpkgs input
would let them move without bumping the whole system. Settings and plugins are
probably possible through Home Manager, but Claude Code writes to its own
settings file, so a read-only store link is likely to get in the way.

<!--docz:hypothesis:end-->

<!--docz:context:start-->
## Context

**Triggered by:** a Claude Code version bump that reached the workstation and
the Beelink but not the Mac, leaving the hosts with different config behaviour.

Nothing in this repo installs Claude Code. Each host has its own native
install that updates on its own schedule. opencode comes from a Homebrew tap on
the Mac only, and Codex is not installed anywhere. None of these versions is
recorded in git, so there is no review step and no way to say which version a
host should be on.

<!--docz:context:end-->

<!--docz:approach:start-->
## Approach

1. Evaluate `claude-code`, `opencode` and `codex` at the nixpkgs revision in
   `flake.lock`, at `nixpkgs-unstable` and at `master`; compare with upstream
   releases and with what is installed on the Mac.
2. Check `cache.nixos.org` for both platforms, and read each package's wrapper
   for self-update behaviour.
3. Read the Home Manager modules `programs.claude-code`, `programs.opencode`
   and `programs.codex` at the pinned Home Manager revision.
4. Inspect the Mac's `~/.claude/settings.json` and `~/.claude/plugins` to see
   what would have to be declared.

Nothing was built or switched. The two Linux hosts were not inspected.

<!--docz:approach:end-->

<!--docz:environment:start-->
## Environment

Checked from `donald-mbp` on 2026-12-21.

| Component | Version / Value |
| --------- | --------------- |
| `nixpkgs` lock | `e62746b`, 2026-10-28 |
| `home-manager` lock | 2026-10-25 |
| Claude Code on the Mac | 2.1.322, native installer, `~/.local/bin/claude` |
| opencode on the Mac | 2.6.6, Homebrew `anomalyco/tap/opencode-v2` |
| Codex on the Mac | not installed |

<!--docz:environment:end-->

<!--docz:findings:start-->
## Findings

### Versions

| Tool | nixpkgs attr | Our lock | nixpkgs-unstable | master | Upstream |
| ---- | ------------ | -------- | ---------------- | ------ | -------- |
| Claude Code | `claude-code` | 2.1.311 | 2.1.347 | 2.1.352 | 2.1.353 |
| opencode | `opencode` | 2.1.4 | 2.5.1 | 2.6.6 | 2.6.6 |
| Codex | `codex` | 0.165.0 | 0.177.4 | 0.179.0 | 0.179.0 |

- There is no `codex-cli` attribute; the package is `codex`.
- nixpkgs keeps up: master has the latest release of opencode and Codex and is
  one patch behind on Claude Code. `nixpkgs-unstable` trails by a few days.
- Our main lock is the real gap. It is two months old, and using it as-is would
  downgrade Claude Code on the Mac from 2.1.322 to 2.1.311.
- opencode shipped six releases in four days (2.6.0 to 2.6.6). A lock gate
  means choosing not to follow that pace.

### Packaging

- All three are on `cache.nixos.org` at `nixpkgs-unstable` for
  `aarch64-darwin` and `x86_64-linux`, so a normal bump needs no source build.
  `master` is often ahead of the cache.
- `claude-code` is unfree and ships the upstream binary. All three hosts
  already set `nixpkgs.config.allowUnfree`.
- The `claude-code` wrapper sets `DISABLE_AUTOUPDATER=1` and
  `DISABLE_INSTALLATION_CHECKS=1`. The `opencode` wrapper sets
  `OPENCODE_DISABLE_AUTOUPDATE`. With those, the lock is the only way a version
  changes.
- The `codex` package sets nothing comparable. How its updater behaves from a
  read-only store path was not tested.

### What is installed today

- Claude Code on the Mac is the native installer: `~/.local/bin/claude` links
  to `~/.local/share/claude/versions/2.1.322`. `~/.claude.json` has
  `installMethod: native` and `autoUpdates: false`.
- `~/.local/bin` is on `home.sessionPath` on both platforms, so a leftover
  native binary can shadow the nix one.
- mise on the Mac still holds `npm:@anthropic-ai/claude-code` 2.1.198, and a
  `claude` shim comes first on `PATH`. It is not in `config/mise`.
- opencode is the `anomalyco/tap/opencode-v2` formula in
  `hosts/macbook/darwin.nix`. No Linux host installs it.

### Settings and plugins through Home Manager

Today the flake manages none of this. `home/common/claude.nix` only links
`~/.claude/statusline-command.sh`; `settings.json` and the plugin directories
are hand-maintained on each host.

The pinned Home Manager ships modules `programs.claude-code`,
`programs.opencode` and `programs.codex`, none of which this repo enables.
Managing settings does not depend on
the `nixpkgs-agents` input; the two fit together through each module's
`package` option.

`programs.claude-code` offers:

| Option | What it does |
| ------ | ------------ |
| `package` | Which Claude Code to install; point it at the gated package |
| `settings` | Contents of `~/.claude/settings.json` |
| `mutableSettings` | Merge declared settings into a writable file at activation instead of linking a read-only one |
| `marketplaces` | Plugin marketplaces as paths or fetched sources, pinned by hash, written with `autoUpdate: false` |
| `plugins` | Plugin directories linked in as personal plugins (Claude Code 2.1.157 or later) |
| `skills`, `agents`, `mcpServers`, `lspServers`, `context` | The matching files under `~/.claude` |

How this meets the current setup on the Mac:

- `settings.json` is a plain writable file (mode 600) that Claude Code edits
  itself: `/model`, effort level, plugin enables. With the default
  `mutableSettings = false` it becomes a store link and those writes fail.
- With `mutableSettings = true`, declared keys win on every switch and
  undeclared keys survive. Removing a declaration does not remove the key from
  the file.
- The file has 33 `enabledPlugins` entries across five marketplaces
  (`donaldgifford-claude-skills`, `claude-plugins-official`, `1password`,
  `docz`, `typesafe-ai`), plus `hooks`, `statusLine`, `autoMode` and a large
  `env` block.
- `env` includes `OTEL_EXPORTER_OTLP_TRACES_HEADERS`. If that holds a
  credential it cannot go into the world-readable nix store; it would need
  sops-nix or to stay undeclared.
- Both Linux hosts run native Claude Code 2.1.353 (`~/.local/bin/claude`), and
  their `settings.json` matched the Mac's except `effortLevel`,
  `cleanupPeriodDays`, `agentPushNotifEnabled` and four plugin entries.
- One value in the file is an absolute home path, which differs between the
  Mac (`/Users`) and Linux (`/home`).

Plugins can be gated in two ways:

- **Marketplace pinning.** Declare each marketplace as a fetched source at a
  fixed revision and keep `enabledPlugins` in `settings`. The plugin version
  then follows the pinned marketplace revision.
- **Direct plugins.** Put plugin directories in `plugins`. This bypasses
  marketplaces and suits plugins from our own repos.

Not verified: whether Claude Code installs an enabled plugin on its own from a
declared marketplace, or still needs `/plugin install` once per host.

`programs.opencode` has the same shape (`settings`, `tui`, `cli`,
`mutableSettings`, `skills`, `agents`, `commands`). It overlaps with
`home/common/configs.nix`, which already links `opencode/opencode.jsonc` out of
the store and leaves `cli.json` to opencode. `programs.codex` has `settings`,
`plugins` and `marketplaces`.

<!--docz:findings:end-->

<!--docz:conclusion:start-->
## Conclusion

**Answer:** Yes for versions. Yes in principle for settings and plugins, with
open points to test before committing to it.

The binaries are straightforward: nixpkgs has all three, they are cached, and
the Claude Code and opencode packages switch off self-update. Settings and
plugins have ready-made Home Manager options, but Claude Code's habit of
writing its own settings file, the possible secret in `env`, and the plugin
install behaviour need a trial on one host.

<!--docz:conclusion:end-->

<!--docz:recommendation:start-->
## Recommendation

Do it in two steps, so the version gate lands without waiting on settings.

**Step 1: gate the versions.**

- Add a flake input `nixpkgs-agents` following `nixpkgs-unstable`, and take
  only `claude-code`, `opencode` and `codex` from it. `just plan
  nixpkgs-agents` previews a bump and `just bump nixpkgs-agents` applies it,
  without touching the system nixpkgs.
- Install through `programs.claude-code.package` (and the opencode and codex
  equivalents) or plain `home.packages`, on all three hosts.
- Remove the `anomalyco/tap/opencode-v2` formula, the native Claude Code
  installs in `~/.local/bin` on each host, and the stale mise npm copy on the
  Mac.
- Cost: a second nixpkgs evaluation, and versions a few days behind upstream.

Decided 2026-12-21: opencode config moves from the out-of-store link in
`home/common/configs.nix` to `programs.opencode.settings`.

Measured when building the Mac config with step 1 in place: closure grows by
about 2.6 GiB. Codex accounts for 2.0 GiB of its own closure (it pulls in
gstreamer), Claude Code about 370 MiB and opencode about 320 MiB, and the
second nixpkgs duplicates some shared libraries.

**Rolled out 2026-12-21** on the Mac, the Beelink and the workstation: all
three run Claude Code 2.1.347 from `nixpkgs-agents`. Each host's traces arrive
in Langfuse under its own `host.name`.

**Step 2: settings.**

- `home/common/claude.nix` sets `mutableSettings = true` and declares the
  shared keys: `effortLevel = "medium"`, `cleanupPeriodDays = 90`, the
  non-secret `env`, `statusLine`, marketplaces and 36 `enabledPlugins`.
- `hooks` stay undeclared: `rex skill setup` installs them, once per host.
- `autoMode` and the OTLP `Authorization` header live in `secrets/claude.json`
  (sops, recipients: me and all three hosts). The Mac joins with the same
  host-key scheme as the NixOS hosts through sops-nix's nix-darwin module.
- The header reaches Claude Code through `otelHeadersHelper`, a script that
  reads the decrypted secret, so it is no longer in `settings.json` or in the
  environment of subprocesses. The helper's headers go with every OTLP export,
  not only traces, and a failing helper stops all exports.
- A Home Manager activation step, `claudeSopsSettings`, writes `autoMode` from
  the secret (with the home directory filled in) and removes
  `env.OTEL_EXPORTER_OTLP_TRACES_HEADERS` and `agentPushNotifEnabled`. On the
  Mac it runs a second time after sops, which installs secrets later than Home
  Manager activates there.

**Step 3: traces through the homelab collector (rolled out 2026-12-22).**
Traces go to `https://otel.fartlab.dev/v1/traces`; the collector copies them
to Tempo and Langfuse with its own Langfuse key (homelab#620). The headers
helper described under step 2 is gone, so no host sends a Langfuse header.
Checked on all three hosts: one trace per host found in both Tempo
(`resource.host.name`) and Langfuse (`attributes.host.name`).

**Native installs removed (2026-12-22).** Renaming `~/.local/bin/claude` was
not enough: on both Linux hosts the native install re-created the link within
a day, pointing at a newer version (2.1.354 and 2.1.355), and it wins on
`PATH`. Sessions still running from a native binary are the likely cause.
`~/.local/share/claude` and the links are now deleted on all three hosts, and
`DISABLE_AUTOUPDATER=1` is in the declared `env` so a stray native copy stays
put. Sessions and settings live in `~/.claude` and were not affected.

**The gate's first cost.** Opus 5.6 and Sonnet 5.6 need Claude Code 2.1.354.
On 2026-12-22 `nixpkgs-unstable` still had 2.1.347 while `master` had 2.1.354,
so `just bump nixpkgs-agents` could not reach them yet.

**Step 4: Claude Code pinned by its release manifest.** To reach 2.1.354+
without waiting for `nixpkgs-unstable`, the package keeps its nixpkgs
packaging but takes its version from `home/common/claude-code-manifest.json`,
Anthropic's own manifest (`downloads.claude.ai/claude-code-releases/<version>/
manifest.zst.json`), through the package's `manifest` argument. `just
bump-claude [version]` refreshes the file, so a version change is one reviewed
diff. The packaging at our locked revision is identical to nixpkgs master's,
so only the binary differs. Considered instead: following nixpkgs `master`
(third nixpkgs evaluation, still a release behind) and waiting for unstable.

**Alternative considered:** keep the three packages on the main `nixpkgs`
input. One lock entry fewer, but every agent bump becomes a whole-system bump,
which is why the main lock is two months old today.

### Open questions

- Does the `claude` link stay gone now that the native installs are deleted
  and `DISABLE_AUTOUPDATER=1` is set? If not, try `DISABLE_UPDATES=1`.
- Answered on the Mac, 2026-12-21: the logs collector accepts exports that
  carry the extra `Authorization` header (a post-switch session's events
  arrived), and the same session's trace reached Langfuse, so the helper's
  header authenticates there.
- Answered on the Mac, 2026-12-21: enabling a plugin in `settings.json` does
  not install it. `rust-analyzer-lsp` and `typescript-native-lsp` showed as
  "not cached" until installed with `/plugin`. Still open: whether a pinned
  `marketplaces` source or the `plugins` option avoids that manual step.
- Does Codex try to self-update or nag when run from the nix store?
- Should Renovate bump `nixpkgs-agents` on a schedule once the runner has nix?

<!--docz:recommendation:end-->

<!--docz:references:start-->
## References

- nixpkgs: `pkgs/by-name/cl/claude-code`, `pkgs/by-name/op/opencode`,
  `pkgs/by-name/co/codex`
- Home Manager: `modules/programs/claude-code`, `modules/programs/opencode.nix`,
  `modules/programs/codex`
- `hosts/macbook/darwin.nix` (opencode formula), `home/common/claude.nix`,
  `home/common/configs.nix`
- INV-0009, which adds another per-tool input in the same spirit

<!--docz:references:end-->
