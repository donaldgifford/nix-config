---
id: DESIGN-0004
title: "Agent picker in the Rex command palette"
status: Draft
author: Donald Gifford
created: 2026-12-20
---

<!-- markdownlint-disable-file MD025 MD041 -->

# DESIGN-0004: Agent picker in the Rex command palette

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

A custom Rex action that lists every agent on every host in the command
palette, the ones that wait for an answer first, and jumps to the one
picked. It gives a keyboard path to what the Activity sidebar shows, and it
can name the host on each row.

This doc is a sketch to track the idea. Nothing is built.

<!--docz:overview:end-->

## Goals and Non-Goals

<!--docz:goals:start-->
### Goals

- One key under the `ctrl+b` leader opens the list.
- A row shows the agent's tab title, its session and host, and its state.
- Blocked agents come first, then working, then the rest.
- Choosing a row shows that session and pane in the Mac app.

<!--docz:goals:end-->

<!--docz:non-goals:start-->
### Non-Goals

- Resource numbers (CPU, memory), as rex-stack's monitor has.
- A pane that stays open. That is
  [DESIGN-0005](0005-agent-panel-as-a-rex-block-plugin.md).
- The phone. Rex for iOS runs actions from the remote server's config, not
  the Mac's.

<!--docz:non-goals:end-->

<!--docz:background:start-->
## Background

[INV-0008](../investigation/0008-survey-rex-addons-for-agent-tooling-ideas.md)
found that Rex already knows each pane's agent, state and message through
the terminal's `program_status` method, and that `rex.ui.pick` shows a
native list from an action. rex-stack reads the same data to build its own
panes.

<!--docz:background:end-->

<!--docz:detailed-design:start-->
## Detailed Design

An action `agent_picker` in `config/rex/init.lua`:

1. For the local server and each server from `rex.servers()`, list the
   sessions, attach, read `session.view`, and call `program_status` on each
   terminal block.
2. Keep the blocks that have a status record with an app. Take the newest
   record.
3. Build `rex.ui.pick` items: `title` from the tab title, `subtitle` from
   the host and session label, `detail` from the state, `icon` by state.
   Sort by state.
4. On a choice, switch the app to that host, session and block.

Reading other servers uses `rex.server(label)`, which the Lua reference
describes and which has not been tried here.

<!--docz:detailed-design:end-->

<!--docz:api-changes:start-->
## API / Interface Changes

A new action in the command palette and a key such as `ctrl+b>a`.

<!--docz:api-changes:end-->

<!--docz:data-model:start-->
## Data Model

None.

<!--docz:data-model:end-->

<!--docz:testing:start-->
## Testing Strategy

`rex config check` on the worktree's `init.lua`, then
`rex do <worktree>/config/rex/init.lua --action agent_picker` with agents
in each state on the Mac and on the Beelink.

<!--docz:testing:end-->

<!--docz:rollout:start-->
## Migration / Rollout Plan

A change to `init.lua` only. It takes effect on the Mac after a pull and
`rex config reload`.

<!--docz:rollout:end-->

<!--docz:open-questions:start-->
## Open Questions

- Does `rex.server(label)` reach the Beelink and the workstation from an
  action in the Mac's config, and how slow is it with a host that is off?
- Which client action selects a pane on another host?
  `session.select` takes `session_id` and `window_id`; the host may need
  `client.host.switch` first.
- The saved hosts have two labels for some machines (`beelink` and
  `beelink-ts`). The list must not show an agent twice.
- Since Server 1.1.0-preview.2, actions in `init.lua` can call any session
  on the server, not only attached ones. Does step 1 still need the attach
  on a server of that version?
- Is this still wanted once Activity has been in use for a while?

<!--docz:open-questions:end-->

<!--docz:references:start-->
## References

- [INV-0008](../investigation/0008-survey-rex-addons-for-agent-tooling-ideas.md)
- [Rex: custom UI](https://www.superlogical.com/rex/docs/customize/custom-ui)
- [Rex: Lua API](https://www.superlogical.com/rex/docs/reference/lua)
- [`config/rex/init.lua`](../../config/rex/init.lua)

<!--docz:references:end-->
