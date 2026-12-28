---
id: INV-0011
title: "Check that hosts run what flake.lock pins and that Renovate keeps it current"
status: Concluded
author: Donald Gifford
created: 2026-12-24
---

<!-- markdownlint-disable-file MD025 MD041 -->

# INV-0011: Check that hosts run what flake.lock pins and that Renovate keeps it current

<!--toc:start-->
<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
- [Question](#question)
- [Hypothesis](#hypothesis)
- [Context](#context)
- [Approach](#approach)
- [Environment](#environment)
- [Findings](#findings)
  - [Every host runs exactly what the lock pins](#every-host-runs-exactly-what-the-lock-pins)
  - [The lock is about two months behind for most inputs](#the-lock-is-about-two-months-behind-for-most-inputs)
  - [Some versions are not governed by the lock at all](#some-versions-are-not-governed-by-the-lock-at-all)
  - [Renovate runs, but has opened one pull request in two months](#renovate-runs-but-has-opened-one-pull-request-in-two-months)
  - [The schedule window and the bot's run time do not overlap](#the-schedule-window-and-the-bots-run-time-do-not-overlap)
  - [Forcing the lock update worked: the runner has Nix](#forcing-the-lock-update-worked-the-runner-has-nix)
  - [As written, the flake only gets all-or-nothing bumps from Renovate](#as-written-the-flake-only-gets-all-or-nothing-bumps-from-renovate)
  - [Other gaps that would remain once the schedule is fixed](#other-gaps-that-would-remain-once-the-schedule-is-fixed)
- [Conclusion](#conclusion)
- [Recommendation](#recommendation)
- [References](#references)
<!-- markdownlint-restore -->
<!--toc:end-->

<!--docz:question:start-->
## Question

Three questions about dependency pinning in this repository:

1. Does each host run exactly what `flake.lock` on `main` pins?
2. How far is `flake.lock` behind its upstreams?
3. Is Renovate opening pull requests to keep the lock current?

<!--docz:question:end-->

<!--docz:hypothesis:start-->
## Hypothesis

The lock is enforced, because every host is built with `--flake` from its
checkout. The lock is expected to be stale, and Renovate is expected not to be
bumping it: no Renovate pull request for `flake.lock` has been seen since
Renovate took the lock over in #134.

<!--docz:hypothesis:end-->

<!--docz:context:start-->
## Context

On 2026-12-23 `nixpkgs-unstable` had been stalled for six days and the agent
CLIs were behind upstream (#189). That raised the wider question of whether
the pins in this repository are both enforced and maintained.

Renovate has owned `flake.lock` and the mise tool pins since #134 (merged
2026-10-25), which also removed Dependabot. The `justfile` recipes (`just
update`, `just bump`, `just retag`) were meant as a stop-gap until Renovate's
weekly lock file maintenance was working.

**Triggered by:** #189, INV-0010

<!--docz:context:end-->

<!--docz:approach:start-->
## Approach

1. On each host, compare the running system's store path
   (`readlink /run/current-system`) with the path that `flake.lock` at
   `origin/main` evaluates to. Equal paths mean the host runs exactly the lock.
2. Run `nix flake update --output-lock-file` into a temporary file and compare
   it with `flake.lock`, input by input. Nothing is written to the repository.
3. Check the pins that live outside `flake.lock`: tag-pinned inputs, the Claude
   Code manifest, the Blood release pin, mise and Homebrew.
4. Read `renovate.json5`, the shared presets in `donaldgifford/renovate-config`,
   the Dependency Dashboard (#131) and every bot pull request in the
   repository's history.

<!--docz:approach:end-->

<!--docz:environment:start-->
## Environment

Measured on 2026-12-24, around 14:00 UTC.

| Component | Version / Value |
| --------- | --------------- |
| `main` | `ed3fdc8` (merge of #190) |
| Mac (`donald-mbp`) | nix-darwin 26.11, Determinate Nix 3.24.1 |
| Beelink, workstation | NixOS 26.11, kernel 6.18.59 |
| Renovate | self-hosted, GitHub App `boop-bot` |
| Renovate config | `renovate.json5`, extending `donaldgifford/renovate-config` (default, `:nix`, `:ci`) |

<!--docz:environment:end-->

<!--docz:findings:start-->
## Findings

### Every host runs exactly what the lock pins

The running system and the system evaluated from `flake.lock` at `ed3fdc8` are
the same store path on all three hosts.

| Host | Checkout | Running system equals the lock's system |
| ---- | -------- | --------------------------------------- |
| Mac | worktree at `ed3fdc8` | Yes (`iy5qpb8k…-darwin-system-26.11.bb0b90d`) |
| Beelink | `main` at `ed3fdc8`, clean | Yes (`kfxipv99…-nixos-system-beelink`) |
| Workstation | `main` at `ed3fdc8`, clean | Yes (`8dqyl443…-nixos-system-workstation`) |

All three report nixpkgs revision `e62746b`, the one in the lock. The agent
CLIs are the same on all three: opencode 2.6.7, Codex 0.180.0, Claude Code
2.1.355.

On both Linux hosts the booted system differs from the running one, because
they were switched without a reboot. The kernel is the same in both, so
nothing is pending a reboot today.

### The lock is about two months behind for most inputs

| Input | Locked | Newest available | Days behind |
| ----- | ------ | ---------------- | ----------- |
| `nixpkgs` (`nixpkgs-unstable`) | 2026-10-28 | 2026-12-17 | 50 |
| `home-manager` | 2026-10-25 | 2026-12-24 | 60 |
| `nix-darwin` | 2026-10-23 | 2026-12-24 | 62 |
| `_1password-shell-plugins` | 2026-10-24 | 2026-12-23 | 60 |
| `rust-overlay` | 2026-10-29 | 2026-12-24 | 56 |
| `disko` | 2026-12-07 | 2026-12-22 | 15 |
| `nixos-hardware` | 2026-12-06 | 2026-12-22 | 16 |
| `sops-nix` | 2026-12-05 | 2026-12-08 | 3 |
| `nixpkgs-agents` (`nixos-unstable-small`) | 2026-12-23 | 2026-12-24 | 1 |
| `herdr` (tag `v0.9.5`) | 2026-10-14 | `v0.9.5` | current |
| `sbomnix` (tag `v1.9.0`) | 2026-10-06 | `v1.10.0` (2026-11-10) | one release |

The four inputs that are close to current were each touched by hand in
December while adding the Beelink, sops-nix and the agent CLIs. Everything
else dates from the last full manual bump on 2026-10-25 to 2026-10-29.

`just outdated` on its default sample of ten packages shows seven behind
`nixpkgs-unstable`, for example neovim 0.12.6 against 0.13.0, ripgrep 15.2.0
against 16.0.0 and gh 2.103.3 against 2.108.0.

All ten commits to `flake.lock` since 2026-10-25 were made by hand. The last
bot commit to the lock was Dependabot's on 2026-04-27.

### Some versions are not governed by the lock at all

| What | How it is pinned | State |
| ---- | ---------------- | ----- |
| Homebrew formulae and casks (Mac) | Not pinned: `autoUpdate` and `upgrade` are on, so every switch takes the newest | 7 formulae and 2 casks outdated right now |
| mise tools | Exact versions in `config/mise/conf.d/global.toml` | 74 updates waiting in Renovate |
| Claude Code | `home/common/claude-code-manifest.json` | 2.1.355; latest is 2.1.358, stable is 2.1.352 |
| Blood | `home/common/blood/sources.json` | 0.0.21; latest is 0.0.22 |

Renovate does not watch the Claude Code manifest or the Blood pin. The
dashboard lists only four managers: github-actions, mise, nix and
renovate-config.

### Renovate runs, but has opened one pull request in two months

Renovate is alive. The Dependency Dashboard (#131) was last rewritten on
2026-12-23, and it detects `flake.nix` with eleven inputs.

Since #134 merged, Renovate has opened exactly one pull request: #135, a
security bump of pnpm, opened 2026-10-25 and closed by the bot on 2026-12-17.
It has never opened one for `flake.lock`.

The dashboard lists 78 updates under "Awaiting Schedule": 74 mise tools, 3
GitHub Actions updates and `chore(deps): lock file maintenance`, which is the
weekly `nix flake update`.

### The schedule window and the bot's run time do not overlap

The shared preset and `renovate.json5` both set the schedule to
`before 6am on monday`, timezone `America/Detroit`.

Every Renovate action since October that carries a timestamp happened at
14:18 UTC, which is 09:18 or 10:18 in Detroit:

| Event | Time (UTC) | Weekday |
| ----- | ---------- | ------- |
| #135 opened | 2026-10-25 14:18:37 | Sunday |
| #135 branch commit | 2026-12-10 14:18:08 | Thursday |
| #135 closed | 2026-12-17 14:18:08 | Thursday |
| #131 dashboard updated | 2026-12-23 14:18:09 | Wednesday |

Under the previous bot identity (`renovate-operator-bot`), pull requests #75
to #79 were opened on Monday 2026-06-01 between 04:04 and 06:04 UTC, which is
inside the window.

This fits a bot that now runs once a day at a time the schedule never allows.
#135 got through because vulnerability updates ignore the schedule. The run
time is inferred from these timestamps; the operator's own schedule was not
inspected.

### Forcing the lock update worked: the runner has Nix

On 2026-12-24 at 14:21 UTC the "lock file maintenance" box on #131 was ticked
by hand. `boop-bot` opened #191 at 14:23 UTC, so it reacts to the dashboard
without waiting for its daily run.

#191 changes only `flake.lock`, and moves nine inputs to exactly the commits a
local `nix flake update` picked the same day. `herdr` and `sbomnix` did not
move, as expected for tag pins. The runner therefore has a working Nix, which
settles the question left open in October.

The pull request's own description still gives the branch schedule as
"before 6am on monday". The schedule is what was holding it back.

Its only check is the gitleaks scan. Nothing built or evaluated the result.

### As written, the flake only gets all-or-nothing bumps from Renovate

A local dry run (`renovate --platform=local --dry-run=lookup
--enabled-managers=nix`, Renovate 44.262.1 from nixpkgs) against `main` returns
no update for any of the eleven inputs, although `home-manager` is 60 days
behind. It plans one branch, `renovate/lock-file-maintenance`, which runs a
plain `nix flake update` and moves every input at once. The dashboard agrees:
no per-input update is listed there either. The version `boop-bot` runs was
not checked.

The nix manager's code explains it. It runs `nix flake update <input>` for a
single input only when it has found an update for that input, and it looks for
one only when the input's commit is written in `flake.nix`. An input given as
`github:owner/repo`, with or without a branch or tag, has only a locked commit
and gets no lookup result.

A second dry run on a scratch copy confirmed the other side. With
`home-manager` written as `github:nix-community/home-manager/<commit>`,
Renovate proposed a digest update to `4614124`, the same commit `nix flake
update` picks. The inputs left unpinned still got nothing.

Three limits follow from the same code:

- **nixpkgs.** A commit-pinned `github:` input follows the repository's
  default branch. For nixpkgs that is `master`, not `nixpkgs-unstable`, so the
  two nixpkgs inputs cannot use this route and stay on lock file maintenance.
  This was read from the code, not tested.
- **Tag pins.** A tag such as `herdr/v0.9.5` is not read as a version, so no
  newer tag is offered. This matches `sbomnix` `v1.10.0` never appearing.
- **Grouping.** The shared `:nix` preset groups nix updates into one branch,
  `nix flake inputs (non-major)`. One pull request per input needs that group
  switched off for this repository.

Packages cannot be bumped one at a time by any of this. A package's version
comes from the nixpkgs commit, so the smallest unit is an input. A CVE fix in
a nixpkgs package arrives with a nixpkgs bump; `just cves` shows what a bump
would fix before it is applied.

### Other gaps that would remain once the schedule is fixed

- **Tag-pinned inputs.** The dashboard shows `herdr` and `sbomnix` as
  `lock file @ <commit>`, and no update for `sbomnix` appears although
  `v1.10.0` was released on 2026-11-10. The comment in `flake.nix` says
  Renovate proposes new tags for these; that has not happened.
- **Queue limits.** The shared preset allows five open pull requests and two
  new ones per hour. With 78 updates waiting, the lock update competes with
  74 mise bumps for five slots.
- **No build check.** The only workflow is `gitleaks.yml`. Nothing evaluates
  or builds the flake on a pull request, so a bot bump would arrive unchecked.
- **Agent CLI gating.** Lock file maintenance moves every branch-tracking
  input in one pull request, `nixpkgs-agents` included. INV-0010 set that
  input up so agent CLI versions move only on purpose.
- **Leftovers.** #136 (repo-guardian, re-adding `.github/dependabot.yml`) and
  #38 are still open. Two Dependabot branches remain. The dashboard warns
  that the lookup for the conda package `imagemagick` fails.

For history: Dependabot opened 99 pull requests against the lock between
2026-04-10 and 2026-06-22, and two were merged.

<!--docz:findings:end-->

<!--docz:conclusion:start-->
## Conclusion

**Answer:** Yes for enforcement, no for upkeep: the locks work, and the
automation that should keep them current does not.

1. Yes. All three hosts run exactly the system `flake.lock` pins.
2. Most inputs are 50 to 62 days behind. The ones that are current were
   bumped by hand this month.
3. No. Renovate sees the flake and had a lock update queued, but never opened
   it on its own. The schedule window (before 06:00 Monday, Detroit) is one
   the bot's daily 14:18 UTC run can never hit. Forced by hand, the update
   worked (#191).
4. Even with the schedule fixed, Renovate would offer only one pull request
   that moves every input. Per-input pull requests need the commit of each
   input written in `flake.nix`.

Homebrew on the Mac is outside the lock and moves on every switch.

<!--docz:conclusion:end-->

<!--docz:recommendation:start-->
## Recommendation

1. **Unblock Renovate.** Either move the bot's run into the window or widen
   the schedule in `donaldgifford/renovate-config` to cover the time it runs.
   The forced run (#191) showed the runner has Nix, so the schedule is the
   only thing to fix here.
2. **Per-input pull requests.** Write each non-nixpkgs input in `flake.nix`
   with its commit (`github:owner/repo/<commit>`), and switch off the
   `nix flake inputs (non-major)` group for this repository. Renovate then
   opens one pull request per input and keeps it rebased. The cost: `just
   update` and `just bump <input>` no longer move those inputs, because the
   commit in `flake.nix` holds them; a hand bump means editing the commit.
3. **nixpkgs through lock file maintenance.** Once the other inputs are
   commit-pinned, the weekly lock file maintenance moves only `nixpkgs`,
   `nixpkgs-agents` and the transitive inputs. That pull request becomes the
   nixpkgs bump, which is where package CVE fixes arrive. Renovate cannot
   split the two nixpkgs inputs, so decide whether `nixpkgs-agents` moving
   weekly with it is acceptable (INV-0010 wanted it deliberate).
4. **Tag pins.** `herdr` and `sbomnix` need either a regex custom manager
   with a post-upgrade `nix flake update <input>` (which the bot's admin
   config must allow), or they stay on `just retag`. The same applies to the
   Claude Code manifest and the Blood pin.
5. **Add a pull request check** that at least evaluates the three
   configurations, before trusting bot bumps.
6. **Give flake updates room in the queue.** Raise `prConcurrentLimit` for
   this repository or group the mise updates, so 74 tool bumps cannot hold
   the five slots.
7. **Until this is in place, bump by hand:** `just plan` to preview, then
   `just update`. The system inputs are two months behind.
8. **Clean up:** close #136 and #38, delete the two stale Dependabot
   branches, and fix or drop the `imagemagick` mise entry.

<!--docz:recommendation:end-->

<!--docz:references:start-->
## References

- [#131](https://github.com/donaldgifford/nix-config/issues/131): Renovate Dependency Dashboard
- [#134](https://github.com/donaldgifford/nix-config/pull/134): Renovate takes over `flake.lock` and mise; Dependabot
  removed
- [#135](https://github.com/donaldgifford/nix-config/pull/135): the only Renovate pull request since #134
- [#191](https://github.com/donaldgifford/nix-config/pull/191): lock file maintenance, forced from the dashboard
- [#189](https://github.com/donaldgifford/nix-config/pull/189): `nixpkgs-agents` moved to `nixos-unstable-small`
- [INV-0010](0010-gate-agent-cli-versions-and-claude-code-settings-behind-the.md):
  gating agent CLI versions behind the lock
- [`renovate.json5`](../../renovate.json5) in this repository
- [`donaldgifford/renovate-config`](https://github.com/donaldgifford/renovate-config):
  `default.json`, `nix.json`, `ci.json`
- [Renovate scheduling](https://docs.renovatebot.com/key-concepts/scheduling/)

<!--docz:references:end-->
