---
id: DESIGN-0005
title: "Agent panel as a Rex block plugin"
status: Draft
author: Donald Gifford
created: 2026-12-20
---

<!-- markdownlint-disable-file MD025 MD041 -->

# DESIGN-0005: Agent panel as a Rex block plugin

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

A pane of our own that stays open and shows agents across hosts, built as a
Rex block plugin: a program that Rex runs, restarts and restores, with its
own block type. This is the supported form of what rex-stack does with a
side pane and a helper program.

This doc is a placeholder. Block plugins came in Rex Server 1.1.0-preview.1,
are not documented, and the changelog calls them unstable. Nothing is built
and nothing is decided.

<!--docz:overview:end-->

## Goals and Non-Goals

<!--docz:goals:start-->
### Goals

- Learn what a block plugin needs: how it is declared, what it must speak,
  and what Rex does for it.
- Decide whether a panel is worth building once
  [DESIGN-0004](0004-agent-picker-in-the-rex-command-palette.md) and
  Activity have been in use.

<!--docz:goals:end-->

<!--docz:non-goals:start-->
### Non-Goals

- Building on the plugin API before it is documented.
- Copying rex-stack's monitor. Its sampling is macOS only.

<!--docz:non-goals:end-->

<!--docz:background:start-->
## Background

From the changelog and from the 1.1.0 server's own API description
([INV-0008](../investigation/0008-survey-rex-addons-for-agent-tooling-ideas.md),
"Rex itself: what UI we can add"):

- A plugin is an external process, declared in `init.lua` with
  `rex.plugin`. `rex config reload` starts, restarts or stops the plugins
  the file declares.
- `rex block new FLAVOR` creates a block of a plugin's type, `rex block
  types` lists the types, and `rex server status` lists the plugins.
- The only UI kind a block can present is `terminal`. The API says more
  kinds may come.
- A plugin's methods can declare actions, which show in the command
  palette.
- A plugin's blocks are saved before a restart and come back after it.
  `server.plugin_restart` works only on the server's own machine.

Only the workstation runs a server with plugins today.

<!--docz:background:end-->

<!--docz:detailed-design:start-->
## Detailed Design

Not designed. The likely shape is a small TUI program that reads agent
states the way DESIGN-0004 does and draws a list that updates from events,
packaged with Nix and declared in `init.lua`.

<!--docz:detailed-design:end-->

<!--docz:api-changes:start-->
## API / Interface Changes

None yet.

<!--docz:api-changes:end-->

<!--docz:data-model:start-->
## Data Model

None.

<!--docz:data-model:end-->

<!--docz:testing:start-->
## Testing Strategy

A first experiment on the workstation: declare a trivial plugin, create its
block from the Mac, and see how the Mac app shows it.

<!--docz:testing:end-->

<!--docz:rollout:start-->
## Migration / Rollout Plan

None yet.

<!--docz:rollout:end-->

<!--docz:open-questions:start-->
## Open Questions

- What does `rex.plugin` take, and what protocol does the plugin's process
  speak to the server?
- Does Rex for Mac 1.0.1 draw a plugin's terminal block, or show it as
  unsupported? The Windows changelog records that change for Windows; the
  Mac changelog does not mention it.
- A plugin runs on the server that declares it. Does a panel for the Mac
  need the Mac's own server on 1.1.0, or can a workstation block sit in a
  Mac session with `--host`?
- Which language? A Go or Rust binary needs a package in this flake; a
  script is simpler to ship.

<!--docz:open-questions:end-->

<!--docz:references:start-->
## References

- [INV-0008](../investigation/0008-survey-rex-addons-for-agent-tooling-ideas.md)
- [Rex changelog](https://www.superlogical.com/rex/changelog), Server
  1.1.0-preview.1
- [rex-stack](https://github.com/tornikegomareli/rex-stack)

<!--docz:references:end-->
