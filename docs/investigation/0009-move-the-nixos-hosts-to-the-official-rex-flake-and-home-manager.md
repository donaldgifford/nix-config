---
id: INV-0009
title: "Move the NixOS hosts to the official Rex flake and home-manager module"
status: Open
author: Donald Gifford
created: 2026-12-20
---

<!-- markdownlint-disable-file MD025 MD041 -->

# INV-0009: Move the NixOS hosts to the official Rex flake and home-manager module

<!--toc:start-->
<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
- [Question](#question)
- [Hypothesis](#hypothesis)
- [Context](#context)
- [Approach](#approach)
- [Environment](#environment)
- [Findings](#findings)
  - [What the docs say](#what-the-docs-say)
- [Conclusion](#conclusion)
- [Recommendation](#recommendation)
- [Open questions](#open-questions)
- [References](#references)
<!-- markdownlint-restore -->
<!--toc:end-->

> **Placeholder.** The decision to make this move is taken. This doc holds
> what is known so far and the questions to answer before the work starts.
> Nothing below has been tested.

<!--docz:question:start-->
## Question

Can Rex's own flake and its home-manager module replace the way the Beelink
and the workstation get their Rex server today, with the same tailnet node
names and without losing running sessions more than once?

<!--docz:question:end-->

<!--docz:hypothesis:start-->
## Hypothesis

Yes. `services.rex.enable` with `services.rex.tailscale` should cover
everything `home/nixos.nix` does by hand, and the first switch on a new host
should no longer need `rex server install` first.

<!--docz:hypothesis:end-->

<!--docz:context:start-->
## Context

Today each NixOS host gets Rex in two steps that Nix does not own:

1. `rex server install ssh://…`, run from the Mac, puts `rex` in
   `~/.local/bin` and writes `rex.service` and `rex.socket`.
2. `home/nixos.nix` adds a `rex.service.d` drop-in for `--tailscale` and
   `--tailscale-hostname <host>-rex`, and declares the enable links by hand.

The links dangle until step 1 has run, so the first switch on a new host
fails unless Rex is installed first (fixed by ordering in `3e5dbf9`). The
server version on each host is whatever was installed last: on 2026-12-20
the Beelink ran 1.0.2-preview.3 and the workstation 1.1.0-preview.1.

Rex now publishes a flake for each channel, with a NixOS module and a
home-manager module.

**Triggered by:** [INV-0008](0008-survey-rex-addons-for-agent-tooling-ideas.md),
"Rex itself: changes since our setup that affect us".

<!--docz:context:end-->

<!--docz:approach:start-->
## Approach

1. Read `home-manager-module.nix` and the NixOS module in the flake for the
   exact options (`services.rex.tailscale.hostname`, `authKeyFile`,
   `extraListen`).
2. Add the flake as an input that follows our nixpkgs where it can, and
   build both hosts without switching.
3. Switch the Beelink first, since it is the test host for the Linux side,
   and check the tailnet node name, the phone, and the Mac's saved hosts.
4. Remove the drop-in, the enable links and the install step from
   `hosts/beelink/README.md`, then do the workstation.

<!--docz:approach:end-->

<!--docz:environment:start-->
## Environment

| Component | Version / Value |
| --------- | --------------- |
| Rex flake | `https://pkgs.superlogical.com/rex/nix/<channel>.tar.gz` (stable, preview) |
| home-manager module | `rex.homeManagerModules.default`: `programs.rex`, `services.rex` |
| NixOS module | `rex.nixosModules.default`: shared server or login server, `programs.rex.devicePolicy` |

<!--docz:environment:end-->

<!--docz:findings:start-->
## Findings

### What the docs say

- The flake packages the release binary for x86-64 and ARM64 Linux; it does
  not build from source. `flake.lock` pins the release, and
  `nix flake update rex` moves it.
- The home-manager module runs a personal server as a systemd user service
  named `rex`, on the same socket every `rex` command uses. It installs
  `rex`, the `xterm-rex` terminfo entry and the SSH fallback.
- `services.rex.tailscale.enable` turns on the built-in Tailscale, with a
  `hostname` option.
- The service stops at logout unless linger is on. `hosts/common/headless.nix`
  already turns linger on.
- On macOS only `programs.rex` may be on; `services.rex` stops the build
  there, because the app runs the server.
- The NixOS module's two modes (shared server, login server) are for
  several users or a root-run server. A personal server is the
  home-manager module's job.

<!--docz:findings:end-->

<!--docz:conclusion:start-->
## Conclusion

**Answer:** Inconclusive; the investigation has not started.

<!--docz:conclusion:end-->

<!--docz:recommendation:start-->
## Recommendation

Do this as its own branch and IMPL, after the questions below are answered.

<!--docz:recommendation:end-->

## Open questions

- Does the module's service keep the Tailscale login in
  `~/.local/state/rex/tsnet`, so the nodes `beelink-rex` and
  `workstation-rex` stay the same devices on the tailnet?
- What happens to the units and the binary that `rex server install` left in
  `~/.config/systemd/user` and `~/.local/bin`? They must be removed before
  the module's units can take their place.
- Which channel: stable, or preview to match the Mac app's update channel?
- Renovate owns `flake.lock`. Does a tarball flake input update cleanly
  there, and do we want Rex servers to move with every lock bump?
- From server 1.1.0-preview.1 Tailscale lives in a helper,
  `rex-net-tailscale`. Does the flake's package carry it?
- Is `programs.rex` useful on the Mac beside `home/common/rex.nix`, or does
  it get in the way of the app's own `rex`?
- A switch that changes Rex restarts the server and ends its sessions. Is
  that acceptable on a lock bump, or should the Rex input be bumped by hand?

<!--docz:references:start-->
## References

- [Rex: Nix and NixOS install](https://www.superlogical.com/rex/docs/linux/installation)
- [Rex: remote access on NixOS](https://www.superlogical.com/rex/docs/linux/remote-access)
- [INV-0008](0008-survey-rex-addons-for-agent-tooling-ideas.md)
- [INV-0007](0007-use-the-beelink-eqr6-to-bring-the-linux-side-level-with-the-mac.md)
- [`home/nixos.nix`](../../home/nixos.nix),
  [`hosts/beelink/README.md`](../../hosts/beelink/README.md)

<!--docz:references:end-->
