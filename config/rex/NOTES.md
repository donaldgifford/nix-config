# Rex Lua notes

Small discoveries about Rex's Lua API that are not in the
[Rex docs](https://www.superlogical.com/rex/docs), kept beside the code that
uses them. Each entry says how we know it:

- **tried**: we ran it, on the version named.
- **read**: seen in someone else's code or a changelog, not run by us.

Add an entry when something took digging to find. Move an entry from *read*
to *tried* once it has run. Longer write-ups live in the docs:
[INV-0008](../../docs/investigation/0008-survey-rex-addons-for-agent-tooling-ideas.md)
and
[DESIGN-0005](../../docs/design/0005-agent-panel-as-a-rex-block-plugin.md).

Versions: everything marked *tried* ran on Rex Server 1.1.0-preview.2 unless
it says otherwise. The Lua block API is experimental and undocumented, so
expect it to change.

## To try next

- **Jump from a row to its pane** (read, barad-rex `lua/barad/init.lua:674`).
  The missing "press enter on a row" for `agents.lua`:

  ```lua
  rex.call("session.attach", { session_id = session_id })
  rex.session.focus_window({ session_id = session_id, window_id = window_id })
  rex.client.queue("session.select", { session_id = session_id, window_id = window_id })
  ```

  The last call is what switches the app, and it needs an interactive
  client. Not tried from a block: a block's module may not have a client to
  queue on, and `agents.lua` does not keep the `window_id` of each row yet.
- **Does a Lua block on the Mac's own server follow its pane's size?** Blocks
  shown with `--host` do not (see "Gotchas").
- **Reading other hosts from a block.** `rex.servers()` was empty on the
  throwaway server.
- **`rex.after(0, fn)` in `init.lua`** might replace the `rex-host-tag`
  systemd service (DESIGN-0003).
- **`rex.exec.login_path()`** might replace the full mise shim path for
  `mdd` in `init.lua`.

## Trying things safely

A throwaway server with its own socket, state and config touches nothing
real (tried):

```sh
rex server run --listen unix:///tmp/rex-lua/s.sock --state-dir /tmp/rex-lua/state \
  --config /tmp/rex-lua/init.lua --restore=false --log-format text > /tmp/rex-lua/server.log 2>&1 &
rex -S unix:///tmp/rex-lua/s.sock --autostart=false block types
```

- Unset `REX_BLOCK` and `REX_SESSION` for commands aimed at it, or they
  target your real pane.
- `rex.log` in a block goes to that server's log, and so do API mistakes:
  an unknown field is "ignored" with a warning that names it. Passing a
  bogus field on purpose is how most of this file was found.
- `rex config check PATH` loads a config without a server, but starts no
  plugin, so it cannot find mistakes inside a block's module.
- `rex capture -b BLOCK` and `rex send-key -b BLOCK j` work on Lua blocks.
- To see a throwaway block in the Mac app: `rex hosts add lua-trial
  unix:///tmp/rex-lua/s.sock`, then `rex block new --host lua-trial FLAVOR`.
  The first try can fail with "the host has not been reached". Remove the
  host afterwards; hosts sync to the phone.
- A fake agent for testing a status list:
  `printf '\033]7501;state=%s:app=%s:msg=%s\033\\' blocked codex "$(printf 'Needs you' | base64)"`,
  then keep the process alive. The record goes when the process exits.

## Declaring a Lua block

All tried.

- `init.lua` declares the plugin; the module is a file beside `init.lua`:

  ```lua
  rex.plugin { name = "dev.gifford.agents", module = "agents" }
  ```

- Rex looks for the module beside the `init.lua` it was given, **not**
  beside the file a symlink points to. That is why `agents.lua` has its own
  link in `home/common/configs.nix`. It also searches `package.path` (read,
  Amber's docs).
- The module runs in a process of its own. `rex.block_type` and `rex.tui`
  exist only there, not in `init.lua` or `rex do`.
- `rex config reload` restarts the plugin when its file changed and keeps
  its blocks.
- `rex.plugin { settings = { … } }` passes values to the module, which reads
  them as `rex.settings` (read, Amber's countdown example).
- `rex.plugin` is a table with a call, so guard with `if rex.plugin then`.
  It is missing before Server 1.1.0.

## `rex.block_type` fields

All tried, except where marked.

| Field | Takes |
| ----- | ----- |
| `name` | The plugin's name plus a flavor: `dev.gifford.agents.panel` |
| `title`, `description` | Strings, shown by `rex block types` |
| `create(self)` | Runs for a new block, and again when it comes back after a reload |
| `draw(self, frame)` | Draws. Runs only while a client shows the block |
| `keys` | Table from key name to `function(self)`: `j`, `space`, … Unknown names are ignored with a warning |
| `key(self, ev)` | Every key; `ev` has `key` and `text` |
| `on` | Table from event name to `function(self, ev)` |
| `methods` | Name to a function, or to `{ description = …, run = fn }` (read). Called with `rex block call -b BLOCK NAME` |
| `options` | Name to a type: `{ path = "string" }` |
| `events` | Name to a table that describes the fields. Not explored |
| `close(self)` | Runs when the block closes |

- `self` has `id`, `state`, `options`, `cache`, and the methods `redraw`,
  `close`, `every`, `after`, `emit`.
- Changing `self.state` in a key handler redraws. From an event handler,
  call `self:redraw()`.
- `self.state` survives a reload. Server 1.1.0-preview.3 saves it about two
  seconds after a change (read, changelog).
- A block's `on` accepts `resize`, `focus`, `paste`, `mouse`, and session
  events such as `session_view_changed`. Other names get "a block never
  receives this event".
- Rex keeps some method names for itself, such as `reset` and `resize`
  (read, Amber's docs).

## Drawing

All tried.

- `frame.width`, `frame.height`. Positions start at 1.
- `frame:print(x, y, text, …)` and `frame:print_right(y, text)`.
- `frame:cut_top(n)` returns the cut rows and then the rest.
  `frame:cut_bottom(n)` returns the rest and then the cut rows. The frame
  itself does not change. `cut_left` and `cut_right` exist too.
- `frame:row(i)`, `frame:fill()`, `frame:apply(style)`.
- `frame:list { items = …, selected = n, selected_style = style, columns = … }`.
  An item is a string or a table of cells. `columns` gives each width: a
  number, `"auto"`, or `{ width = "auto", max_width = 28 }`.
- `frame:hints { { key = "q", label = "close" } }`.
- `rex.tui.style { bold = true, fg = "cyan", dim = true, reverse = true }`
  returns a style. Call it with text to style the text: `bold("Agents")`.
  A styled cell can go in a list row.
- `rex.tui.field { text = … }` and `rex.tui.text_view { text = … }` build
  the input and scrolling-text widgets. Not used yet.

## Reading sessions and agents

All tried from a block's module.

```lua
local list = rex.call("session.list", {})                         -- .sessions[] { session_id, label }
local view = rex.call("session.view", { session_id = id })        -- .windows[].layers[].blocks[]
local st = rex.call("block.method", { session_id = id, block_id = b.block_id, method = "program_status" })
-- st.records[] { state, app, effective_app, msg, title, updated_at, id? }
```

- No `session.attach` is needed for these reads from a block's module.
  `rex do` scripts and `init.lua` actions on older servers did need it
  (`host-tag.lua` still calls it).
- A terminal block has `creator_name == "com.superlogical.terminal"`.
- A record with an `id` is a sub-task of the program; the one without is
  the program itself.
- `rex.on("terminal.program_status_changed", fn)` at the top of the module
  hears every session. With `terminal.program_status_removed` and
  `session_destroyed` it keeps a list current with no polling.
- `rex.every(seconds, fn)` works at the top of the module, and
  `self:every` inside a block.

## Opening things from Lua

- **A block in a split, from an action** (tried; found in Amber's countdown
  example):

  ```lua
  rex.session.new_split({
    anchor_id = ctx.block_id, direction = "horizontal", side = "after", focus = true,
    layout = rex.layout.block({ flavor = "dev.gifford.agents.panel" }),
  })
  ```

- **A terminal that runs one command** (read, barad-rex):

  ```lua
  rex.layout.block({
    flavor = "com.superlogical.terminal.shell",
    options = { command = { "ssh", "name.exe.xyz" }, shell = "none", login = false },
  })
  ```

  The same layout goes to `rex.session.new_window`, `new_split`, or
  `new_layer { bounds = { 0.12, 0.12, 0.76, 0.76 } }` for a floating pane.
- **A picker and a text prompt** (read, barad-rex): `rex.ui.pick { title,
  placeholder, items = { { id, title, subtitle, icon, detail } } }` and
  `rex.ui.input { title, value, placeholder, confirm }`. Both return `nil`
  and a reason when cancelled.
- **Label a block to find it again** (read, barad-rex):
  `rex.session.set_block_label { session_id, block_id, label }`, then parse
  the label on the next action. It is the plugin's only saved state.
- **Come back after a server restart** (read, barad-rex): `rex.set(
  "resume.trust.NAME", { command = { … }, detect = true })`.

## Gotchas

- **API calls fail inside `pcall`** (tried): "cannot call the API here:
  inside pcall, a metamethod, an iterator, or a function a library function
  calls". `rex.ui.*` has the same rule (read).
- **A block shown from another host does not get the pane's size** (tried):
  with `--host` it stays at 80 by 24, built-in blocks included. On the
  Mac's own server a built-in block took its pane's size.
- **A block nobody views does not draw** (tried): `rex capture` returns
  nothing until a client shows it or a key is sent.
- **No shell-outs with `os.execute` or `io.popen`** (read, Amber's docs):
  use `rex.exec(argv, { timeout = seconds })`. `io.open` and `os.getenv` do
  work (tried, `init.lua` uses both).
- **Lua is GopherLua, a Lua 5.1 in Go** (tried, name is in the binary): no
  `vim.*`, no LuaJIT `ffi`, no C modules. `bit`, `utf8` and `string.pack`
  arrive in Server 1.1.0-preview.3 (read, changelog).
- **Upgrading a Linux server does not restart it** (tried): after `rex
  server install ssh://…` from the Mac, run `systemctl --user daemon-reload`
  and `systemctl --user restart rex.service` on the host.
- **A server restart keeps panes** (tried): sessions and panes come back,
  and Claude Code resumes when `rex block call -b "$REX_BLOCK"
  program_resume_records` shows a trusted record.
