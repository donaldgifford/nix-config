-- Rex config. Key bindings are Rex's defaults: the tmux/herdr ctrl+b prefix
-- map was removed (INV-0004) to try the built-in cmd keys and the quick
-- switcher (cmd+p). Add bindings back here only where a default is missing.
-- Docs: https://www.superlogical.com/rex/docs/customize/key-sequences
-- Apply:   rex config reload   (Rex doesn't watch this file)
-- Inspect: rex config check / rex keymap / rex -C donald-mbp actions

-- ── Session restore: resume rules (INV-0004) ─────────────────────────────
-- After a server restart Rex can bring Claude Code back in its pane. Only
-- resume it under ~/code. rex.set is newer than 0.1.0-preview.21, where
-- calling it is a load error, so guard it until every machine has updated.
-- Docs: https://www.superlogical.com/rex/docs/customize/resume-rules
if rex.set then
  rex.set("resume.trust.claude.dir", "~/code")
end

-- ── Lazygit popup ────────────────────────────────────────────────────────
-- Floating layer in the focused pane's directory; closes when lazygit exits.
-- Tried as a split in #159 and moved back to floating.
-- lazygit is a mise tool, started by its shim path: Rex starts the command
-- with the server's PATH, which has no mise tools on it. $HOME is left for
-- the pane's shell to expand: this file is read on the Mac, but the popup can
-- open on another host (the Beelink), where HOME differs.
local TERMINAL = "com.superlogical.terminal"
local LAZYGIT = { "/bin/sh", "-c", 'exec "$HOME/.local/share/mise/shims/lazygit"' }

local function focused_dir(ctx)
  -- Ask where the foreground process really is. "pwd" only knows what a
  -- program reported with OSC 7, and our zsh doesn't report it.
  local p = rex.block.call(TERMINAL, "process", { block_id = ctx.block_id })
  local cwd = p and p.foreground and p.foreground.cwd
  if cwd then return cwd end
  local r = rex.block.call(TERMINAL, "pwd", { block_id = ctx.block_id })
  local pwd = r and r.pwd
  if not pwd then return nil end
  -- OSC 7 reports file://host/path; take the path.
  return pwd:match("^file://[^/]*(/.*)$") or pwd
end

-- A `run` function that opens `command` in a floating layer over the window,
-- in the focused pane's directory. The layer closes when the command exits.
local function popup(command)
  return function(ctx)
    local _, err = rex.session.new_layer({
      bounds = { 0.05, 0.05, 0.9, 0.9 },
      focus = true,
      layout = rex.layout.block({
        flavor = TERMINAL .. ".shell",
        options = { command = command, cwd = focused_dir(ctx) },
      }),
    })
    if err ~= nil then error(err, 0) end
  end
end

rex.action({
  name = "lazygit_popup",
  title = "Lazygit Popup",
  description = "Open lazygit in a floating layer, in the focused pane's directory",
  category = "Tools",
  keywords = "git lg commit diff", -- command palette search
  run = popup(LAZYGIT),
})
rex.bind("ctrl+cmd+g", "lazygit_popup") -- no Rex default uses this chord

-- ── GitHub popups ────────────────────────────────────────────────────────
-- gh extensions, both TUIs: gh-dash (PRs and issues) and gh-enhance (Actions
-- runs of the pane's repo). `gh` is the Nix one, found by name.
-- Not the mise shim: gh has no mise version set, so the shim only works by
-- falling through to another gh on PATH.
rex.action({
  name = "gh_dash_popup",
  title = "GitHub Dashboard Popup",
  description = "Open gh dash (pull requests and issues) in a floating layer",
  category = "Tools",
  keywords = "gh dash github pr pull request issues",
  run = popup({ "gh", "dash" }),
})

rex.action({
  name = "gh_enhance_popup",
  title = "GitHub Actions Popup",
  description = "Open gh enhance (Actions runs of this repo) in a floating layer",
  category = "Tools",
  keywords = "gh enhance github actions ci runs checks workflow",
  run = popup({ "gh", "enhance" }),
})

-- ── mddog split ──────────────────────────────────────────────────────────
-- Markdown reader in a split to the right of the focused pane, so a doc can
-- be read next to the work. With no file argument `mdd` lists the Markdown
-- files of the focused pane's repo or directory: type to filter, enter to
-- open, ctrl+p for the list again, q to close.
-- The mise shim, by path, for the same reason as lazygit above ("command
-- not found: mdd" otherwise).
local MDD = { "/bin/sh", "-c", 'exec "$HOME/.local/share/mise/shims/mdd"' }

rex.action({
  name = "mddog_split",
  title = "mddog Split",
  description = "Pick a Markdown file to read beside the focused pane",
  category = "Tools",
  keywords = "mdd markdown md docs docz read", -- command palette search
  run = function(ctx)
    local _, err = rex.session.new_split({
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block({
        flavor = TERMINAL .. ".shell",
        options = { command = MDD, cwd = focused_dir(ctx) },
      }),
    })
    if err ~= nil then error(err, 0) end
  end,
})
rex.bind("ctrl+cmd+m", "mddog_split") -- no Rex default uses this chord

-- ── Leader keys ──────────────────────────────────────────────────────────
-- tmux-style prefix with Neovim-style chains. ctrl+b now only starts a
-- sequence: programs in the terminal no longer receive it. Escape cancels.
-- Hints for the next key show when "Show Key Sequence Hints" is on
-- (pinned in hosts/macbook/darwin.nix). The ctrl+cmd chords above stay.
-- Docs: https://www.superlogical.com/rex/docs/customize/key-sequences
rex.bind("ctrl+b>g>g", "lazygit_popup")
rex.bind("ctrl+b>g>d", "gh_dash_popup")
rex.bind("ctrl+b>g>e", "gh_enhance_popup")
rex.bind("ctrl+b>m>p", "mddog_split")
rex.bind("ctrl+b>shift+/", "client.key_hints.show") -- "?" is written shift+/
