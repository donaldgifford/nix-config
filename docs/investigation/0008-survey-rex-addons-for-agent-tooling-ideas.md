---
id: INV-0008
title: "Survey Rex addons for agent tooling ideas"
status: Open
author: Donald Gifford
created: 2026-12-20
---

<!-- markdownlint-disable-file MD025 MD041 -->

# INV-0008: Survey Rex addons for agent tooling ideas

<!--toc:start-->
<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
- [Question](#question)
- [Hypothesis](#hypothesis)
- [Context](#context)
- [Approach](#approach)
- [Environment](#environment)
- [Findings](#findings)
  - [rex-stack: what it is](#rex-stack-what-it-is)
  - [rex-stack: how a part is built](#rex-stack-how-a-part-is-built)
  - [rex-stack: agent monitor](#rex-stack-agent-monitor)
  - [rex-stack: GitHub pane](#rex-stack-github-pane)
  - [rex-stack: agent review of a pull request](#rex-stack-agent-review-of-a-pull-request)
  - [rex-stack: the other parts](#rex-stack-the-other-parts)
  - [rex-stack: fit with this repo](#rex-stack-fit-with-this-repo)
  - [Rex itself: versions on our hosts](#rex-itself-versions-on-our-hosts)
  - [Rex itself: the releases of 2026-12-21](#rex-itself-the-releases-of-2026-12-21)
  - [Amber, a plugin manager for Rex](#amber-a-plugin-manager-for-rex)
  - [barad-rex, and the same idea for other sandbox providers](#barad-rex-and-the-same-idea-for-other-sandbox-providers)
  - [Rex itself: the sidebar and agents that wait](#rex-itself-the-sidebar-and-agents-that-wait)
  - [Rex itself: what UI we can add](#rex-itself-what-ui-we-can-add)
  - [Rex itself: changes since our setup that affect us](#rex-itself-changes-since-our-setup-that-affect-us)
  - [Rex itself: post-quantum page](#rex-itself-post-quantum-page)
  - [Other repos](#other-repos)
- [Conclusion](#conclusion)
- [Recommendation](#recommendation)
- [Open questions](#open-questions)
- [References](#references)
<!-- markdownlint-restore -->
<!--toc:end-->

<!--docz:question:start-->
## Question

Which ideas from other people's Rex addons are worth building into our own
Rex setup (`config/rex/init.lua`), and what does each one need from Rex and
from the machine?

This is a survey of several repos. The first is
[tornikegomareli/rex-stack](https://github.com/tornikegomareli/rex-stack),
with the most attention on its agent monitor and its GitHub and review
integration. The goal is to learn what is there, not to adopt a repo as it
is.

<!--docz:question:end-->

<!--docz:hypothesis:start-->
## Hypothesis

Most of the value is in a few small ideas that Rex's own API already
supports: which agent runs in which pane, what state it reports, and sending
text to it. Those can be written in our own Lua with little code. The large
parts (a full resource dashboard, a GitHub client) are better left as
reference, because we already have `gh dash`, `gh enhance`, lazygit and
Hunk.

<!--docz:hypothesis:end-->

<!--docz:context:start-->
## Context

Rex replaced tmux and herdr on the Mac in PR #140, and the Beelink and the
workstation now run Rex servers too (INV-0007). Our Rex config is small: 128
lines with four custom actions (lazygit, `gh dash`, `gh enhance`, mddog)
behind a `ctrl+b` leader. Several Claude Code sessions often run at once, on
the Mac and on the Beelink, and nothing in our setup shows them together.

**Triggered by:** a look at rex-stack's README, in particular its agent
monitor. Related: INV-0004 (Rex settings), INV-0007 (Beelink).

<!--docz:context:end-->

<!--docz:approach:start-->
## Approach

For each repo:

1. Read the README, then the source of the parts of interest. Nothing from
   the repo is installed or run.
2. Note how each part talks to Rex, what it needs on the machine, and what
   it changes outside its own folder.
3. Check the Rex calls it depends on against our own server with a
   read-only `rex do` script.
4. Compare with what this repo already has, and sort each idea into: build
   our own, try as is, or skip.

<!--docz:approach:end-->

<!--docz:environment:start-->
## Environment

| Component | Version / Value |
| --------- | --------------- |
| Rex (donald-mbp) | 1.0.2-preview.2, API revision 37 (supports 0 to 37) |
| rex-stack | commit `e8abb38` (2026-12-20), plugin version 0.2.0, `rex_api = 24` |
| Hunk | 0.18.0, from mise |
| Go | 1.26.6, from mise (rex-stack's `go.mod` asks for 1.26.0) |
| rexd | not installed |

The Beelink and the workstation run newer servers; see "Rex itself:
versions on our hosts".

<!--docz:environment:end-->

<!--docz:findings:start-->
## Findings

### rex-stack: what it is

rex-stack is one person's full Rex setup for running several coding agents,
shared as it is. It is larger than its README suggests at first: 11 parts,
one Go program (`rexstack`) that does almost all the work, and a thin Lua
file for each part. The three packages read for this survey
(`internal/rex`, `internal/monitor`, `internal/prs`) are about 10,000 lines
of Go, tests included.

| Part | What it does |
| ---- | ------------ |
| GitHub | Pull requests and issues of the pane's repository, with the agent on each branch |
| Monitor | CPU, memory, power, network, disk and ports of each agent's processes |
| Agent Undo | Stops destructive commands, shows what they would destroy, keeps an APFS copy |
| Skills | Searches an agent's skills and puts the picked ones in its prompt |
| Anatomy | Draws the module graph of a repository, with what an agent changes |
| Review | Claude Code's edits as diffs to accept or reject, with Rex as the IDE |
| Checkpoints | A git commit on its own ref after every agent turn |
| Files | A file tree that opens files in nvim |
| Snapshots | A pane as a PNG, with secrets masked |
| TUIs | Terminal UIs that Claude writes from a json-render spec |
| Resume | Claude Code sessions back after a Rex restart |

It installs through [rexd](https://github.com/tornikegomareli/rexd), the
same author's plugin manager, which clones the repo under
`~/.local/share/rexd/plugins` and runs `go build` (and `npm ci` for the
TUIs part) at install time. Each part can be installed alone.

### rex-stack: how a part is built

Every part follows one pattern, and the pattern is the most reusable thing
in the repo.

1. A Lua action in the Rex config finds or opens a pane with a fixed label
   (`monitor`, `github`). The same key focuses the pane, and closes it when
   it already has the focus. This is `side_pane` in
   `rex/lua/rexstack/util.lua`, about 40 lines.
2. The pane runs the Go helper with `shell = "none"`, at a fixed width in
   columns. The width is worked out from the focused pane's size, and the
   helper turns off the app's Autobalance Splits for a second so the pane
   keeps it.
3. The helper reads Rex by running `rex do -e` with a small Lua script, and
   acts on Rex with `rex api call`. It finds the `rex` command through
   `REX_BIN_DIR`, then `PATH`, then the path inside the Mac app.

The Lua script that lists agents uses `session.list`, `session.view`, and
three terminal block methods: `process`, `program_status` and `ports`. `program_status` is what a program reported to Rex with
OSC 7501. Run against our server for this session, it returned:

```json
{
  "fg": { "argv0": "/Users/donaldgifford/.local/bin/claude", "name": "2.1.322" },
  "status": { "records": [ {
    "effective_app": "claude-code",
    "state": "working",
    "msg": "Writing /tmp/rex-probe/probe.lua",
    "owner": { "name": "2.1.322", "pid": 39400 }
  } ] },
  "ports": { "ports": {}, "processes": {}, "status": "ok" }
}
```

So Rex already knows, for every pane, which agent runs there, its state
(`working`, `idle`, `blocked`, `waiting`, `error`), a one-line message, the
agent's pid, and the ports its processes listen on. No hook or wrapper
around Claude Code is needed. For agents that report nothing, rex-stack
falls back to the process name (`claude`, `codex`, `opencode`, and seven
more).

One detail to check before copying: the script calls `session.attach` on
every session each time it runs, which is every 3 seconds in the monitor.
The probe above did not need it for the current session. Whether it is
needed for other sessions, and what else it does, is not known.

### rex-stack: agent monitor

For each agent, the monitor adds up every process under the agent's pid and
shows totals, a ranked list, a one-minute chart for the selected row, and a
log of events.

| What | How |
| ---- | --- |
| Agents and their state | `program_status` through `rex do`, every 3 seconds |
| Process tree | `sysctl kern.proc.all`, every second |
| CPU, memory, disk, energy | `proc_pid_rusage` (`RUSAGE_INFO_V6`) through cgo, 10 times a second |
| Network | one run of `/usr/bin/nettop` a second |
| Ports | Rex's `ports` block method |
| Machine CPU and memory | `host_processor_info`, `host_statistics64`, memory pressure from `sysctl` |

Notes from the source:

- **macOS only.** The sampling is in `proc_darwin.go`, with cgo against
  `libproc` and Mach. There is no Linux file, so it cannot build for the
  Beelink or the workstation.
- **Local only.** It reads pids on the machine it runs on. An agent in a
  pane on another host would need the monitor to run there. (This follows
  from the design; it was not tested.)
- **Ending processes is done with care.** A process is named by pid and
  start time, and both are checked again before each signal, so a reused
  pid is never signaled. `x` sends SIGTERM to the tree, deepest first; `X`
  sends SIGKILL. launchd, the monitor and its parent are refused.
- **Process names hide arguments** (only `argv[0]`, plus the script name
  for interpreters), because arguments can hold secrets.
- **The event log is the cheap part.** It compares each reading with the
  last and logs: agent started, ended, finished a turn, waits for you,
  stopped on an error, a port opened or closed, CPU over one core, memory
  over 2 GB. The agent events need only `program_status`. The whole of
  `events.go` is 159 lines.

The drawing code (`view.go`, `model.go`, `canvas.go`, `term.go`,
`color.go`) is about 2,600 lines and is where most of the size goes.

### rex-stack: GitHub pane

A side pane with three tabs (pull requests, issues, all repos) for the
repository of the pane where the key was pressed. It reads GitHub with `gh`
once a minute, the 50 newest of each, and keeps the last read so the pane
opens at once.

**Which agent works on which pull request.** For every terminal pane it
reads the folder, then the folder's git branch and GitHub remotes. The pane
that "owns" a pull request is one whose branch is the head branch and whose
remotes include the repository; an agent that reported most recently wins
over a plain shell. This is `Owner` in `internal/prs/panes.go`, about 30
lines, and it works with our worktree-per-branch workflow without any
bookkeeping.

**Send to an agent (`s`).** One GraphQL query gathers what the pull request
asks for: a conflict with the base, failing checks (the last 60 log lines of
up to 4 failed jobs), unresolved review threads, reviews that request
changes, and comments since the last commit. Each comment is cut at 3,000
bytes, and the person's own comments are left out. It shows the text and
the target before sending. Then:

- An agent runs in the pane: the text goes in with the terminal's `input`
  method as one paste followed by enter. It refuses when the agent's state
  is `blocked` or `waiting`, because the paste would answer the prompt.
- The pane shows a shell: it writes the text to a file and types
  `claude "$(cat file)"`, with `--resume` if a Claude Code session in that
  folder ended on that branch.
- An issue with no free agent: a new pane runs
  `claude --worktree=issue-N "<text>"`.

The README itself gives the warning that matters here: comments and issues
come from anyone who can write them, and the agent may act on them.

**Checkout, merge, clean up.** `c` runs `gh pr checkout` into a worktree and
opens a pane there. `m` merges after asking, or turns on auto-merge. `x`
lists the branches, worktrees and panes that merged pull requests left
behind and removes them, keeping anything with unmerged commits or
uncommitted changes.

### rex-stack: agent review of a pull request

`R` starts Claude Code in a new pane, in a worktree of the branch, with a
fixed prompt and
`--disallowedTools Edit Write NotebookEdit "Bash(git push:*)" "Bash(git commit:*)" "Bash(gh:*)"`.
The prompt asks for the findings as one JSON array at the end of the last
message (`path`, `line`, `severity`, `body`). The pane then reads that array
out of the session's `.jsonl` file, lists the findings, and posts the picked
ones as one GitHub review (`event: COMMENT`) through `gh api`. A finding on
a line inside the diff becomes a line comment; the rest go in the review's
text.

With Hunk installed, the diff opens in Hunk instead, and Claude leaves each
finding as a Hunk note on its line (`hunk session comment apply`). Notes
the person writes in Hunk go to the agent with the rest of the feedback.

Two things to keep in mind:

- The tool list is a deny list. Other Bash commands stay available to the
  review agent.
- It reads Claude Code's private files: the layout of
  `~/.claude/projects/<folder>/<session>.jsonl`, the `gitBranch` field, and
  `"subtype":"turn_duration"` as the sign that a turn ended. A Claude Code
  update can break any of these.

### rex-stack: the other parts

Read from the README only; the source was not reviewed.

| Part | Note for us |
| ---- | ----------- |
| Review (IDE) | Speaks the protocol of Claude Code's editor plugins: MCP over a local WebSocket, found by a lock file in `~/.claude/ide`. Forces a prompt before every edit. |
| Checkpoints | Commits to `refs/rexstack/checkpoints/*` after each turn; index, HEAD and branches are untouched. Refs stay until deleted by hand. |
| Agent Undo | A `PreToolUse` hook added to `~/.claude/settings.json`. Copies are APFS clones, so macOS only. |
| Resume | `SessionStart` and `SessionEnd` hooks in `~/.claude/settings.json`. Overlaps with Rex's own resume rules, which our `init.lua` already sets. |
| Skills | Reads skill usage counts and token sizes; inserts `/name` into the prompt. |
| Anatomy | Module graph drawn with the kitty graphics protocol. Exact for Go, by name for other languages. |
| Files | A neo-tree-like pane that swaps the agent's pane for nvim. We have yazi and neo-tree. |
| Snapshots | Pane to PNG with emails and tokens masked. |
| TUIs | An MCP server and a skill so Claude can open a json-render TUI beside its pane. Needs Node.js 24 and a Chromium browser for pictures. |

### rex-stack: fit with this repo

- **Install model.** rexd builds from source into `~/.local/share` at
  install time, outside Nix. Go comes from mise here, and commands that Rex
  starts do not have mise tools on `PATH`, so the helper's own calls to
  `gh` would work (Nix) but anything from mise would not.
- **Platform.** The monitor and Agent Undo are macOS only. Two of our three
  hosts are Linux.
- **Settings.** Our `~/.claude/settings.json` is not managed by Nix (see
  `home/common/claude.nix`), so the hook-based parts could write to it, but
  they would add hooks that this repo does not record.
- **Keys.** Its leader option takes over one key for all parts. Our leader
  is `ctrl+b` with two-letter chains; binding its actions by name
  (`rexstack_monitor`, `rexstack_github`) would fit.
- **Overlap.** `gh dash` and `gh enhance` already cover lists of pull
  requests and Actions runs. What they lack is the link to agents: who
  works on a branch, and sending feedback to that pane.

### Rex itself: versions on our hosts

Read on 2026-12-20 from the changelog, the docs (`llms-full.txt`) and
`rex whoami` against each server. The three servers run three versions:

| Host | Server | API revision |
| ---- | ------ | ------------ |
| donald-mbp (app 1.0.1, build 2429) | 1.0.2-preview.2 | 37 |
| beelink | 1.0.2-preview.3 | 41 |
| workstation | 1.1.0-preview.1 | 57 |

The newest server release is 1.1.0-preview.1 (2026-12-18), so only the
workstation has it. The Mac app is the newest Mac release.

### Rex itself: the releases of 2026-12-21

Read on 2026-12-22. Three releases came out on 2026-12-21: Rex for Mac
1.0.2-preview.1 (build 2490), Rex for iOS 1.0.4-preview.2488 and Rex Server
1.1.0-preview.2.

| Host | Server running | Note |
| ---- | -------------- | ---- |
| donald-mbp (app 1.0.2-preview.1, build 2490) | 1.1.0-preview.2, API revision 64 | Restarted on 2026-12-22; until then the server process from 2026-12-09 still ran 1.0.2-preview.2. All ten sessions came back, and this Claude Code session resumed itself. `rex block types` now lists the file browser and the viewer. |
| beelink | 1.1.0-preview.2, API revision 64 | Upgraded on 2026-12-22, across the helper split: `rex-net-tailscale` and `rex-net-pair` were installed and the tailnet node came back. All four sessions returned; one Claude Code pane resumed, and one started with `--model` did not. |
| workstation | 1.1.0-preview.2, API revision 64 | Upgraded on 2026-12-22. All three sessions came back, and the one Claude Code pane resumed itself. The tailnet node runs. |

A day later, on 2026-12-22, came Rex Server 1.1.0-preview.3, Rex for Mac
1.0.2-preview.2 (build 2512, still carrying server 1.1.0-preview.2) and Rex
for iOS 1.0.4. No host has them as of 2026-12-23: the Mac app is still
build 2490. For us, server 1.1.0-preview.3 saves a Lua block's `self.state`
on its own, lets a plugin's timers call any session, gives Lua plugins
`rex.fs` and adds `rex.profile`; it also brings Claude Code back after a
restart when it was started with a long command line. The Mac release makes
a pane from a block on another host connect straight to that host. The docs
gained Lua profiling and library pages, and still say nothing about Lua
blocks.

Upgrading a Linux server takes two steps. Re-running `rex server install
ssh://donald@<ip> --label <host> --channel preview` from the Mac replaces
`rex`, `rex-net-pair` and `rex-net-tailscale` in `~/.local/bin` but leaves
the old server running. On the host, `systemctl --user daemon-reload` and
`systemctl --user restart rex.service` then start the new version. The
drop-in from `home/nixos.nix` survives the install.

What the releases change for us:

| Change | Release | For us |
| ------ | ------- | ------ |
| Panes show plugin blocks that draw a terminal interface; typing, find, copy mode and font size work in them | Mac 1.0.2-preview.1 | The Mac can show a block plugin. Answers an open question of DESIGN-0005. |
| Custom blocks written in Lua: `rex.block_type` declares one, `rex.tui` draws it (lists, text fields, wrapped text, key hints, images) | Server 1.1.0-preview.2 | A panel can live in `config/rex/` with no binary and no Nix package. Experimental and not documented. `rex config reload` restarts the plugin and keeps its blocks. |
| Actions and key functions in `init.lua` can call any session on the server, not only attached ones | Server 1.1.0-preview.2 | Helps the agent picker (DESIGN-0004). Whether a `rex do` script still needs `session.attach` is not tested. |
| `rex.exec.login_path()` returns the login shell's PATH | Server 1.1.0-preview.2 | `init.lua` commands can find mise tools; could replace the full shim path for `mdd`. |
| `rex.after(0, fn)` runs after server start and after each reload | Server 1.1.0-preview.2 | Might replace the `rex-host-tag` user service (DESIGN-0003). Not tested. |
| `rex.log` writes to the server log with file and line | Server 1.1.0-preview.2 | Before, its output was dropped. |
| `rex.sleep` pauses only its own action; `rex.time_left()`; `rex.fs`, `rex.text`, `rex.time`, `rex.lock`, `rex.json.array` | Server 1.1.0-preview.2 | More to build a Lua block with. |
| File viewer block (`com.superlogical.viewer.file`); the file browser opens files in a split; `open.handlers` picks the block per file type | Server 1.1.0-preview.2 | A built-in viewer for text, CSV, JSON and pictures. `mdd` stays for Markdown unless the viewer renders it. |
| Drag files out of a file browser, and between file browsers and terminals on different machines | Mac 1.0.2-preview.1 | Another way to move files to the Linux hosts. |
| `rex server start` warns when paired devices cannot connect, such as when `rex-net-pair` is missing | Server 1.1.0-preview.2 | A check for the helper split after an upgrade. |
| Control then Space on the key bar sends Control-Space; several `ssh://` addresses are tried in order | iOS 1.0.4-preview.2488 | Nothing to configure. |

### Amber, a plugin manager for Rex

Looked at on 2026-12-23: [Amber](https://github.com/rawnly/amber) v0.2.5,
Apache-2.0, alpha. It is a Lua library that `init.lua` loads plus a Go
command, `amber`. Plugins are GitHub repositories declared in
`amber.setup`, in the style of lazy.nvim.

- Config load never installs. `amber install` clones the plugins to
  `~/.local/share/rex/plugins` and records each commit in `amber-lock.json`.
- Plugins are Lua with the Rex server's rights. Nothing is sandboxed.
- It is not in nixpkgs. Its own install is a Homebrew tap or a `curl | sh`
  script, which INV-0010 moved us away from.

Tested on a throwaway server: three plugins installed, the lockfile was
written, an example action ran, and the example Lua block
(`rawnly.example-countdown.timer`) was offered by the server.

In this repo Amber is a tag-pinned flake input, `amber-rex`, built in
`home/common/rex.nix` with `buildGo127Module` (its `go.mod` needs Go 1.27).
The library is linked at `~/.local/share/rex/amber`, the path Amber's
installer uses, and `init.lua` loads it when the file exists. The lockfile
is `config/rex/amber-lock.json`, so plugin commits are reviewed in git like
nvim's `lazy-lock.json`. No plugin is declared yet. The Mac config builds
and the Nix-built `amber doctor` passed against the throwaway server; the
Linux hosts were only dry-run.

Its countdown example showed how an action opens a block:
`rex.session.new_split { anchor_id = ctx.block_id, direction = "horizontal",
side = "after", focus = true, layout = rex.layout.block { flavor = … } }`.
`init.lua` uses that for "Open Agents Panel". It also showed `rex.plugin {
settings = … }`, read in the block as `rex.settings`, and `methods` entries
of the form `{ description = …, run = fn }`.

### barad-rex, and the same idea for other sandbox providers

Read on 2026-12-23 at commit `b0666a3`:
[barad-rex](https://github.com/barad-io/barad-rex), MIT, one Lua file of
2139 lines and a test file. Nothing from it was run.

It is not a block plugin. It registers six actions and some key bindings,
and every screen is Rex's own picker (`rex.ui.pick`) or input
(`rex.ui.input`).

| Concept | How barad-rex does it | For another provider |
| ------- | --------------------- | -------------------- |
| List sessions | `rex.exec` on `barad sessions list --json`, shown in a picker | Needs a list command with JSON. `exe ls` has one. |
| Open a session | A plain terminal block whose command is `barad --single <id>`, placed with `rex.session.new_window` | Any command that attaches works, such as `ssh NAME.exe.xyz`. |
| Second shell | `barad shell <id>` in a split (`rex.session.new_split`) | The same `ssh` command again. |
| Create | A two-step picker, then `barad sessions new … --json` | `exe new --name=…`. |
| Which pane is which | The block label, `barad · <harness> · <id>`, parsed on every action; program status (OSC 7501) as a fallback | Labels carry over. The fallback needs the remote program to send OSC 7501. |
| Grouping | One Rex session per provider project, one window per cloud session | A provider without projects gets one Rex session. |
| After a server restart | A `resume.trust` rule with `detect = true`, so Rex runs the attach command again | The same rule with the provider's command. |
| Sign-in | Left to the CLI; an auth error offers a floating pane running `barad login` | Left to `ssh` and the provider's own login. |
| Jump to an open session | `session.attach`, `rex.session.focus_window`, then `rex.client.queue("session.select", { session_id, window_id })` | Unchanged. This is also the missing "jump" for our agent panel. |

About 55 to 60 percent of the file is not about Barad: scanning the
workspace, opening or focusing a window, floating panes, the split helper,
error sorting around `rex.exec`. Its test file has a 860-line stand-in for
the `rex` global that runs on plain `lua5.1` and could be reused for any
action plugin. Neither helps with `rex.tui` blocks.

What does not carry over is what the `barad` program does inside the pane:
it draws the agent and reports status, titles and resume commands to Rex.
With plain `ssh`, a tab shows a shell. Status would have to come from the
agent on the remote machine, through the ssh pane or through a Rex server
on the VM.

That is the choice for exe.dev. `exe-vm-up` already puts a Rex server on a
VM and adds it as a host, which gives real remote sessions, Activity and
Program Resume with no plugin. A barad-style plugin would add the picker
and "new VM" flow on top of `exe ls` and `exe new`, and could open either
an `ssh` pane (light, no server on the VM) or the VM's Rex host. Providers
with only an attach command (`sprite console`, `daytona ssh`, `modal shell`)
fit the `ssh` pane shape; those CLIs were not checked.

To watch for if barad-rex itself is installed: it rebinds `cmd+d`,
`cmd+enter` and `shift+cmd+arrows` unless `split_opens_shell = false`, and
"Archive" erases the VM after one confirmation.

### Rex itself: the sidebar and agents that wait

Rex has a built-in view of agent states across sessions, called Activity.
This answers the first open question and replaces the "agent list of our
own" candidate for most uses.

- **Activity** (`client.sidebar.activity.toggle`, default `cmd+.`) turns the
  sidebar into a list of tabs whose programs reported a status. It groups by
  session or by priority (blocked, failed, done, working, idle).
  `pane.view_activity` opens the same list as a popup.
- **We have it off.** `hosts/macbook/darwin.nix` pins
  `Workspace.sidebarShowsActivity = false`, with
  `Workspace.activityGrouping = "priority"` already set.
- **Signals for "waits for you"** are settings under Notifications → Program
  Activity, each also an action that `rex do` can call: tab indicators,
  animated blocked tabs (the icon bounces and the message scrolls), macOS
  notifications that open the tab when clicked, a Dock badge with the count,
  and sounds. Each of the four states (working, blocked, error, done) can
  have its own choice of these and its own sound. None of these are pinned
  in `darwin.nix`, so they are at their defaults.
- **Idle agents** drop out of Activity once seen, unless "Include idle
  processes in activity" is on.
- **Hosts** are in the sidebar already: the tab filter searches sessions and
  hosts, and there are actions to connect, disconnect and switch hosts. How
  a session's host is drawn in the Mac sidebar was not checked from here.

Tried on the Mac on 2026-12-20 with a script that reports working, blocked
and done. Activity grouped the rows under Blocked, Working and Done. Each
row has the tab's title on the first line (the program and its folder, or
the title the program set), the session label on the second, and the status
message below: a "Waiting for permission" card with the message for a
blocked row, a scrolling line for a working one. A plain shell's title is
cut off in the middle of its path
(`bash ~/code/nix-config/.clau…`), and no row in the test named a host; all
were local.

The same test run on the Beelink and the workstation showed both in the
Mac's Activity list, under Blocked, in one list with the local tabs. So
Activity covers every connected host. The rows carried nothing from Rex
that names the host: the only way to tell them apart was the session label
and the message, where the test had put the host name itself.

With the host tag in the session label (`bee · naos-m2-threading`), rows
from the Beelink are told apart in the Mac's Activity list and in Rex for
iOS's Activity view, which shows the same groups, labels and messages.
Labels are kept on the server, so every client sees them.

What the sidebar shows for a row cannot be changed with a template. The
text comes from four things we do control:

| Text | Set with |
| ---- | -------- |
| Session label | `session.set_label` (agents already name sessions: `rex.agents.names-sessions`) |
| Tab label | `session.set_window_label`, `rex window rename` |
| Pane label | `session.set_block_label`, `rex block rename` |
| Status and message | An OSC 7501 report from the program in the pane |

A long-running `rex do --all` script can set labels from events
(`terminal.pwd_changed`, `terminal.process_changed`,
`terminal.program_status_changed`, `window_created`), for example to put the
git branch or the host in a tab's label. `rex.on` does not work in
`init.lua`, so such a script needs something to keep it running.

OSC 7501 is open to any program, not only agents. A shell function of five
lines can make `nrs`, `just build` or a long `nix flake check` show as
working, done or failed in the sidebar, with the same notifications and
sounds as an agent. The docs give the function.

The docs say a "unified priority inbox view" and push notifications to the
phone are planned.

### Rex itself: what UI we can add

From the docs and from the 1.1.0 server's own API description
(`rex -S workstation-ts api describe …`). Rex has no way to add native
widgets, sidebar sections, toolbar buttons or a status bar. What it offers:

| Surface | What it is | Limits |
| ------- | ---------- | ------ |
| `rex.ui.pick`, `rex.ui.input` | A list or a text field in the command palette, from a custom action. Items have a title, subtitle, icon (16 names), detail text, multi-select, and free text with `allow_other`. Up to 2,000 items. | Only inside an action's `run`. Shown on every connected app, the phone too; the first answer wins. |
| Custom actions | Entries in the command palette with title, category, keywords and typed arguments. | |
| Key sequences and modes | Leader chains with a hints panel, named modes that can be exclusive, and bindings that apply only inside the switcher, palette and Activity lists. | A mode binding must name an action. |
| Floating layers | A pane over the window at chosen bounds. Layers can be raised, lowered, resized and minimized to a corner (`session.set_layer_state`). | |
| Splits at a set ratio, with labels | How rex-stack pins its side panes. | Autobalance evens them out unless paused. |
| Sidebar and tab text | Labels, and OSC 7501 reports: state, kind, a 0 to 100 progress pie, a message, and child records with their own titles. | No layout control. |
| Pictures in a pane | The kitty graphics protocol. | Drawn by the program in the pane. |
| Block plugins (server 1.1.0-preview.1) | A program of ours that Rex runs and restarts, offering its own block type. Its methods can declare actions that show in the command palette, and its blocks survive a server restart. Declared with `rex.plugin` in `init.lua`. | The only UI kind is `terminal`; the API says more kinds may come. Not documented yet. Restart is local-only. |

So every custom "panel" is a terminal program in a pane, and the native
pieces we can drive are the command palette, key hints and the sidebar's
text.

### Rex itself: changes since our setup that affect us

| Change | Version | Effect on this repo |
| ------ | ------- | ------------------- |
| Official flake with NixOS and home-manager modules (`programs.rex`, `services.rex`, `services.rex.tailscale` with `hostname`) | docs | Would replace the `rex server install` step, the `rex.service.d` drop-in and the hand-made enable links in `home/nixos.nix`, and the "install Rex before the first switch" ordering. |
| `rex.exec.session` runs a command on the session's host | Server 1.0.2-preview.1 | An action in the Mac's `init.lua` can ask the remote host for a value (its `HOME`, a git branch) instead of leaving it to `/bin/sh -c`. |
| `rex send --submit` pastes and presses enter as one input | Server 1.0.2-preview.1 | The supported way to send text to an agent; no need to copy rex-stack's `input` call. |
| `rex.block("name", { session = ... })` handles | Server 1.0.2-preview.1 and .2 | Shorter Lua than `rex.block.call` with IDs. |
| Keys bound inside `switcher`, `palette` and `activity` modes | Mac 1.0.1 | `rex.bind("activity/j", "client.list.next")` gives vim keys in those lists. |
| `client.key_hints.show` inside a sequence opens the full panel | Mac 1.0.1 | Our `ctrl+b>shift+/` binding now does this. |
| `rex forward ssh-agent` | Server 1.0.0 | Git signing and ssh in Beelink panes can use the Mac's 1Password agent. Not tried. |
| `BROWSER=rex-open` on Linux servers; sign-in ports forwarded to the Mac | Server 1.0.0, Mac 1.0.1 | Sign-in flows started on the Beelink (Claude Code, `gh auth`) open and finish on the Mac. Not tried. |
| `rex cp`, and file drops that upload into the remote shell's folder | Server 1.0.0, Mac 1.0.1 | Replaces `scp` for moving files to the Linux hosts. |
| Resume rules keep chosen environment variables; `detect = true` resumes programs that report nothing, such as `ssh` | Server 1.0.0 | Could bring back more than Claude Code after a restart. |
| `rex.set` exists on every host | all three servers | The `if rex.set then` guard in `init.lua` is no longer needed. |
| Block plugins: third-party blocks with a terminal UI, declared with `rex.plugin` in `init.lua` | Server 1.1.0-preview.1 | The supported way to build something like rex-stack's side panes. Not documented yet, and the changelog calls it unstable. |
| `--host` on `rex split`, `rex run`, `rex new`: a block on another host inside your session | Server 1.1.0-preview.1 | A Beelink pane beside a Mac pane in one tab. Only the workstation runs this version. |
| File browser block (`com.superlogical.fs.browser`) | Server 1.1.0-preview.1 | A built-in answer to rex-stack's Files part. API and CLI only for now. |
| Tailscale and pairing moved out of `rex` into `rex-net-tailscale` and `rex-net-pair` | Server 1.1.0-preview.1 | Each install must carry the helpers or the tailnet node turns off. To check on the workstation, which updated on 2026-12-19. |

### Rex itself: post-quantum page

The page lists each connection Rex makes. Against our setup (INV-0006):

| Connection we use | State |
| ----------------- | ----- |
| Mac and phone to `*-rex` tailnet nodes over HTTPS | Hybrid ML-KEM key exchange (TLS, and WireGuard between devices that support it). |
| Built-in Tailscale to Tailscale's coordination servers | Classical X25519. Terminal traffic does not pass through them. Waiting on Tailscale. |
| `ssh://` endpoints from the Mac | The page warns that Apple's `ssh` picks a classical exchange. Ours does not: `ssh -v donald@10.10.10.14` negotiated `mlkem768x25519-sha256` with OpenSSH 10.6p1, because `home/common/ssh.nix` limits `KexAlgorithms` and uses the nixpkgs `ssh`. |
| Rex for iOS's own SSH client | Classical only. The phone reaches our hosts over the tailnet, not SSH, so this does not apply unless an `ssh://` host is added on the phone. |
| Package and app signatures | Classical: RSA-4096 for Linux packages, Apple's and Sparkle's (Ed25519) for the Mac app. |

Rex for iOS 1.0.3 can also create a P-384 key in the keychain in place of
the P-256 Secure Enclave key, which bears on the phone login keys still
open in INV-0006.

### Other repos

To be added as they are surveyed, one group of sections for each.

<!--docz:findings:end-->

<!--docz:conclusion:start-->
## Conclusion

**Answer:** Inconclusive; the survey is open while more repos are read.

Rex itself already covers the first thing we wanted: a view of every agent
and a signal when one waits. It is built in as Activity and is turned off in
our config.

For rex-stack, the hypothesis holds so far. The ideas worth having rest on
a small part of Rex's API that was confirmed on our server: `program_status`
gives each pane's agent and state, `ports` gives its listeners, and
`input` sends text to it. The parts of rex-stack that are large (the
resource sampling and drawing, the GitHub client) are also the parts tied
to macOS or already covered by tools we have.

<!--docz:conclusion:end-->

<!--docz:recommendation:start-->
## Recommendation

Start with what Rex already has, before building anything. None of this is
decided.

**Settings and config we can change now:**

- Turn Activity on in the sidebar and choose the signals for blocked agents
  (notification, Dock badge, sound, animation), then pin the choices in
  `hosts/macbook/darwin.nix`. The preference keys for the notification
  settings need to be read from the app after setting them once.
- Bind Activity under the leader (for example `ctrl+b>a`), and add vim keys
  in the `activity` and `switcher` modes.
- Add an OSC 7501 shell function so `nrs`, `just` recipes and other long
  commands report working, done and failed.
- Remove the `if rex.set then` guard.

**Worth an IMPL or a trial:**

- Move the NixOS hosts to Rex's flake and home-manager module, replacing the
  drop-in and enable links in `home/nixos.nix`.
- A label script (`rex do --all`) that puts the branch or host in tab
  labels, if Activity alone does not show enough.
- Bring the Mac and the Beelink to server 1.1.0-preview.2 to try `--host`
  blocks and Lua blocks. The workstation's tailnet node runs on 1.1.0, so
  the Tailscale helper split is fine there. The Mac only needs its server
  restarted. Session Restore brings back sessions, tabs and panes, and
  resumes Claude Code where a resume record exists; other programs come
  back as a shell in the same folder.

**From rex-stack, after the above:**

1. **Agent list of our own.** Mostly replaced by Activity. What is left is
   anything Activity does not show; decide after using it for a while.
2. **Try the monitor part alone on the Mac**, to see whether the resource
   numbers are useful day to day before building anything like them. It
   needs rexd and a Go build outside Nix, so treat it as a trial like the
   terminal-browser one, not as a config change.
3. **Send pull request feedback to the agent on its branch.** The owner
   match and the gather query are small and fit our worktree workflow. It
   could start as a script behind a `ctrl+b>g` chord, with the same
   show-before-send step, `rex.ui.pick` for the choice of pull request, and
   `rex send --submit` for the send.
4. **Review flow.** Compare with the review tooling we already have
   (code-review skills, docz-review, Hunk) before copying anything. The
   Hunk notes idea is the new part.

Skip for now: Files, Resume, Snapshots, Skills. Look again later: Agent
Undo, Checkpoints, Anatomy, TUIs.

<!--docz:recommendation:end-->

## Open questions

- ~~Does Rex have a built-in view of agent states across sessions?~~ Yes:
  Activity. See "Rex itself: the sidebar and agents that wait".
- ~~Which Rex versions run on the Beelink and the workstation?~~ See "Rex
  itself: versions on our hosts". All three are newer than the API revision
  rex-stack asks for.
- ~~Does Activity on the Mac include tabs on the Beelink and the
  workstation, and how does a row show its host?~~ It includes them, and a
  row does not show its host. The host has to go in a label.
- Which `com.superlogical.rex` preference keys hold the Program Activity
  settings, so they can be pinned?
- ~~Is `session.attach` needed to act on other sessions from a `rex do`
  script?~~ Yes. Without it `session.set_label` on another session fails
  with "stream is not attached to session" (409). What else attaching does,
  such as showing the script as a client of the session, is not known.
- A prototype that prefixes each Beelink session label with `bee · ` worked
  for existing, renamed and new sessions (2026-12-20). Still to see: whether
  it holds up when an agent renames its own session, and whether the prefix
  gets in the way of `-s LABEL` targeting.
- What keeps a `rex do --all` label script running on each host: a systemd
  user unit and a launchd agent, or a block plugin once those are
  documented?
- Does Rex's home-manager module work beside the server the Mac app runs,
  and does it conflict with `home/common/rex.nix`?

<!--docz:references:start-->
## References

- [rex-stack](https://github.com/tornikegomareli/rex-stack), read at commit
  `e8abb38`; MIT license
- [rexd](https://github.com/tornikegomareli/rexd),
  [rexlauncher](https://github.com/tornikegomareli/rexlauncher),
  [rex-claude-accounts](https://github.com/tornikegomareli/rex-claude-accounts)
  (same author, not read yet)
- [Hunk](https://github.com/modem-dev/hunk)
- [claudecode.nvim protocol notes](https://github.com/coder/claudecode.nvim/blob/main/PROTOCOL.md)
- [Rex docs](https://www.superlogical.com/rex/docs),
  [changelog](https://www.superlogical.com/rex/changelog),
  [post-quantum page](https://www.superlogical.com/rex/docs/security/post-quantum),
  [Program Status Protocol](https://www.superlogical.com/rex/docs/build/program-status),
  [Nix and NixOS install](https://www.superlogical.com/rex/docs/linux/installation)
- [INV-0006](0006-post-quantum-readiness-of-ssh-and-git-signing-in-this-setup.md)
  (post-quantum SSH)
- [INV-0004](0004-audit-rex-settings-for-home-manager.md) (Rex settings)
- [INV-0007](0007-use-the-beelink-eqr6-to-bring-the-linux-side-level-with-the-mac.md)
  (Beelink)
- [`config/rex/init.lua`](../../config/rex/init.lua)

<!--docz:references:end-->
