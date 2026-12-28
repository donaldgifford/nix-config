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
  - [What a trial block showed](#what-a-trial-block-showed)
  - [What a prototype panel showed](#what-a-prototype-panel-showed)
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
and 1.1.0-preview.2 added blocks written in Lua. Neither is documented, and
the changelog calls them unstable. Nothing is built and nothing is decided.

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

Since Server 1.1.0-preview.2 (2026-12-21) a block can also be written in
Lua with no external process: `rex.block_type` declares it and `rex.tui`
draws it, with lists, text fields, wrapped text, key hints and images.
`rex config reload` restarts the plugin and keeps its blocks, and `rex
config check` shows which file runs. Rex for Mac 1.0.2-preview.1 shows
plugin blocks that draw a terminal interface.

All three hosts run Server 1.1.0-preview.2 since 2026-12-22.

### What a trial block showed

A trial on 2026-12-22 against a throwaway 1.1.0-preview.2 server (`rex
server run --listen unix:///tmp/… --state-dir … --config …`), with the API
worked out from the server's error messages, since nothing is documented:

- `init.lua` declares the plugin: `rex.plugin { name = "dev.gifford.hello",
  module = "hello" }`. The module is `hello.lua` beside `init.lua`. The
  server runs it in a process of its own, and `rex config reload` restarts
  it when the file changed.
- The module calls `rex.block_type { … }` while it loads. `rex.block_type`
  and `rex.tui` exist only there, not in `init.lua` or `rex do`.
- Fields it takes: `name` (the plugin's name plus a flavor, such as
  `dev.gifford.hello.hello`), `title`, `description`, `options`,
  `create(self)`, `draw(self, frame)`, `key(self, ev)`, `keys` (a table
  from key to `function(self)`), `on`, `events`, `methods`, `close`. An
  unknown field is ignored with a warning in the server log.
- `self` has `id`, `options`, `state` and `cache`, and `self:close()`.
  A key handler that changes `self.state` causes a redraw.
- `frame` has `width` and `height`, and `print(x, y, text)`,
  `print_right(y, text)`, `row(i)`, `fill`, `apply(style)`, `list { items,
  selected, selected_style }`, `hints { { key, label } }`, `field` and
  `text_view`. Positions start at 1.
- `frame:cut_top(n)` returns the cut rows and then the rest;
  `frame:cut_bottom(n)` returns the rest and then the cut rows. The frame
  itself does not change.
- `rex.tui.style { bold = true, fg = "cyan" }` returns a style; calling it
  with text, `style(text)`, gives styled text. `rex.tui.field` and
  `rex.tui.text_view` build the other widgets.
- `rex.log` in the module goes to the server log. `rex capture` and `rex
  send-key` work on the block.
- A block on another server can sit in a Mac session: `rex block new --host
  LABEL FLAVOR`, once the host is in `rex hosts`. The first try can fail
  with "the host has not been reached".

### What a prototype panel showed

A second trial on 2026-12-23, on the same kind of throwaway server, built
the panel itself: `config/rex/agents.lua`, not yet declared in `init.lua`.
Test sessions reported statuses with OSC 7501, as an agent's hook does.

- The module can read every session with no `session.attach`:
  `rex.call("session.list", {})`, `rex.call("session.view", { session_id =
  … })`, then `rex.call("block.method", { session_id = …, block_id = …,
  method = "program_status" })` for each terminal block.
- `rex.on` at the top of the module hears events from every session.
  `terminal.program_status_changed`, `terminal.program_status_removed` and
  `session_destroyed` are enough to keep the list current: a new status
  showed in the panel, and a killed session left it, with no key pressed.
- `self:redraw()` draws the block again. `self` also has `every`, `after`
  and `emit`, and `rex.every` works at the top of the module.
- A block's own `on` table takes `resize`, `focus`, `paste` and `mouse`,
  and session events such as `session_view_changed`. Other names are
  refused with "a block never receives this event".
- `frame:list` takes rows that are tables of cells, with `columns` giving
  each width: a number, `"auto"`, or `{ width = "auto", max_width = 28 }`.
  A cell can be styled text.
- `options` maps an option name to a type, such as `{ path = "string" }`.
  `methods` maps a name to a function or a table.
- API calls fail inside `pcall`: "cannot call the API here".
- The block draws only while a client shows it. A block nobody views stays
  blank, and `rex capture` on it returns nothing.
- `rex.servers()` was empty on the throwaway server, so reading other hosts
  from the module is not tested.

<!--docz:background:end-->

<!--docz:detailed-design:start-->
## Detailed Design

Not final. The prototype in `config/rex/agents.lua` is a Lua block that
reads each terminal's `program_status`, draws a list with `rex.tui` sorted
by state, and refreshes from events. It needs no binary and no Nix package. An external TUI program declared with
`rex.plugin` is the fallback if the Lua API cannot do it.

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

A first experiment: declare a trivial `rex.block_type` block on a server
running 1.1.0-preview.2, create it with `rex block new`, and see how the Mac
app shows it.

<!--docz:testing:end-->

<!--docz:rollout:start-->
## Migration / Rollout Plan

None yet.

<!--docz:rollout:end-->

<!--docz:open-questions:start-->
## Open Questions

- What does `rex.plugin` take, and what protocol does the plugin's process
  speak to the server?
- ~~Does Rex for Mac 1.0.1 draw a plugin's terminal block, or show it as
  unsupported?~~ Rex for Mac 1.0.2-preview.1 does. Seen on our Mac on
  2026-12-22: the trial block drew its header, list, selection and hints
  in a split, moving the selection worked, and `q` closed it.
- ~~The trial block drew 24 rows in a pane that was taller, so the hints
  sat in the middle of the pane. Does the frame follow the pane's size?~~
  The cause is `--host`, not Lua. On 2026-12-23 a built-in file browser
  placed with `--host` also stayed at 80 by 24, while the same block on the
  Mac's own server took its pane's size. A block shown from another host
  does not get the pane's size in this version. Still to see: that a Lua
  block on the Mac's own server follows its pane and redraws on resize.
- ~~What do `rex.block_type` and `rex.tui` take?~~ See "What a trial block
  showed" and "What a prototype panel showed". Still unknown: what `events`
  declares, and how the module reads other hosts. The jump from a row to
  its pane is likely `rex.session.focus_window` and then
  `rex.client.queue("session.select", …)`, as barad-rex does (INV-0008);
  not tried from a block.
- ~~`config/rex/init.lua` is linked as one file. A module beside it needs
  its own link in `home/common/configs.nix`, or the whole directory
  linked.~~ It has its own link. Rex looks for the module beside the
  `init.lua` it was given, not beside the file that link points to, so the
  link is needed. The link points at the main checkout, so the panel cannot
  run on a real server from a worktree; it needs the merge first.
- ~~A plugin runs on the server that declares it. Does a panel for the Mac
  need the Mac's own server on 1.1.0, or can a workstation block sit in a
  Mac session with `--host`?~~ Both work now: every server is on 1.1.0, and
  `--host` placed a block from another server in a Mac session.
- ~~Which language?~~ Lua first, since Server 1.1.0-preview.2 runs Lua
  blocks itself. A Go or Rust binary only if Lua falls short.

<!--docz:open-questions:end-->

<!--docz:references:start-->
## References

- [INV-0008](../investigation/0008-survey-rex-addons-for-agent-tooling-ideas.md)
- [Rex changelog](https://www.superlogical.com/rex/changelog), Server
  1.1.0-preview.1 and 1.1.0-preview.2, Mac 1.0.2-preview.1
- [rex-stack](https://github.com/tornikegomareli/rex-stack)

<!--docz:references:end-->
