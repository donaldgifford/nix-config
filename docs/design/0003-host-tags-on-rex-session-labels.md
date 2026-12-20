---
id: DESIGN-0003
title: "Host tags on Rex session labels"
status: Draft
author: Donald Gifford
created: 2026-12-20
---

<!-- markdownlint-disable-file MD025 MD041 -->

# DESIGN-0003: Host tags on Rex session labels

<!--toc:start-->
<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
- [Overview](#overview)
- [Goals and Non-Goals](#goals-and-non-goals)
  - [Goals](#goals)
  - [Non-Goals](#non-goals)
- [Background](#background)
- [Detailed Design](#detailed-design)
- [API / Interface Changes](#api--interface-changes)
- [Data Model](#data-model)
- [Testing Strategy](#testing-strategy)
- [Migration / Rollout Plan](#migration--rollout-plan)
- [Open Questions](#open-questions)
- [References](#references)
<!-- markdownlint-restore -->
<!--toc:end-->

<!--docz:overview:start-->
## Overview

Each NixOS host keeps a short tag in front of every Rex session label on its
server, such as `bee · impl-0002-search`. Rex's Activity list shows sessions
from every host in one list and does not say which host a row is on, so the
tag is how a row is told apart on the Mac and on the phone.

<!--docz:overview:end-->

## Goals and Non-Goals

<!--docz:goals:start-->
### Goals

- Every session on the Beelink reads `bee · …` and on the workstation
  `ws · …`, in every client.
- The tag holds when a session is created or renamed, by a person or by an
  agent.
- It is declared in this repo and needs no step by hand on a host.

<!--docz:goals:end-->

<!--docz:non-goals:start-->
### Non-Goals

- Tagging sessions on the Mac. A label with no tag is local.
- Changing tab or pane labels.
- Changing how Rex draws a row.

<!--docz:non-goals:end-->

<!--docz:background:start-->
## Background

A session's label is kept by the server that owns the session, so every
client reads the same text. Rex sends events only to a running `rex do`
script, not to `init.lua`, so something has to keep a script running on each
host. See [INV-0008](../investigation/0008-survey-rex-addons-for-agent-tooling-ideas.md),
"Rex itself: the sidebar and agents that wait".

<!--docz:background:end-->

<!--docz:detailed-design:start-->
## Detailed Design

- `config/rex/host-tag.lua` takes `tag=NAME`. At start it tags every
  session, then handles `session_created` and `session_label_changed`. A
  label that already starts with the tag is left alone. It calls
  `session.attach` before `session.set_label`, which Rex requires for a
  session other than the script's own.
- `home/nixos.nix` declares the user service `rex-host-tag`. It runs
  `rex do <script> tag=<tag> --all`, restarts on exit, and is tied to
  `rex.service` (`After`, `PartOf`) and wanted by both `default.target` and
  `rex.service`. The script is read from the Nix store, so a switch updates
  it.
- The tag comes from a map of host name to tag in the same file: `beelink`
  to `bee`, `workstation` to `ws`. A host missing from the map fails the
  build.

<!--docz:detailed-design:end-->

<!--docz:api-changes:start-->
## API / Interface Changes

Session labels on the Linux hosts change. A command that names a session by
its label, such as `rex -s impl-0002-search …`, has to use the tagged label
or the session's ID.

<!--docz:api-changes:end-->

<!--docz:data-model:start-->
## Data Model

None.

<!--docz:data-model:end-->

<!--docz:testing:start-->
## Testing Strategy

Done on 2026-12-20: the script run from the Mac against both hosts, and run
on the Beelink as a transient systemd user unit. Existing, new and renamed
sessions were tagged, and the Mac and the phone showed the tags.

Also done on 2026-12-20, after a switch to this branch on each host:

- The workstation started the unit for the first time on the switch, with
  nothing started by hand, and tagged a session an agent had named
  (`ws · backstage-api-standards-inv`).
- The Beelink restarted the unit on the switch that changed it.

The first version of the unit was wanted only by `rex.service`. On the
Beelink, where Rex was already running, it was enabled and never started.
Adding `default.target` fixed that.

Still to see on each host:

1. The service comes back after `systemctl --user restart rex`.
2. An agent that renames its own session mid-task keeps the tag.

<!--docz:testing:end-->

<!--docz:rollout:start-->
## Migration / Rollout Plan

1. Switch the Beelink to the branch. Done.
2. Switch the workstation. Done.
3. Merge, then put both hosts back on `main`.

To back out, remove the service and rename the sessions; the tags do not go
away by themselves.

<!--docz:rollout:end-->

<!--docz:open-questions:start-->
## Open Questions

- Does the script's `session.attach` show it as a client of every session,
  and does that matter?
- Should the tag be a setting in `home/hosts/<host>.nix` instead of a map in
  `home/nixos.nix`?
- When the hosts move to Rex's home-manager module
  ([INV-0009](../investigation/0009-move-the-nixos-hosts-to-the-official-rex-flake-and-home-manager.md)),
  the path to `rex` in the unit changes.
- If Rex later shows the host on a row itself, this can be removed.

<!--docz:open-questions:end-->

<!--docz:references:start-->
## References

- [INV-0008](../investigation/0008-survey-rex-addons-for-agent-tooling-ideas.md)
- [`config/rex/host-tag.lua`](../../config/rex/host-tag.lua),
  [`home/nixos.nix`](../../home/nixos.nix)
- [Rex: Lua events](https://www.superlogical.com/rex/docs/automate/lua-events)

<!--docz:references:end-->
