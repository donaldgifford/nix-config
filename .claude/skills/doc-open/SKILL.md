---
name: doc-open
description: Open a Markdown or docz document in a Rex split pane with mddog (mdd), beside the Claude pane. Use when the user asks to open, show or view a doc, INV, RFC, ADR, design or IMPL "in a split", "in mdd", "next to me" or "so I can read it", for example "open INV-0006" or "show me that doc".
---

# doc-open

Open a document in a Rex split with mddog so the user can read it while
replying here. The pane reloads when the file changes.

1. **Find the file.**
   - A path: use it.
   - A docz id such as `INV-0006` or `RFC-0002`: the file is under `docs/`,
     named with the four-digit number, for example
     `docs/investigation/0006-*.md`. If more than one file matches, ask.
2. **Open it.** Run, with an absolute path:

   ```bash
   "$CLAUDE_PROJECT_DIR/.claude/hooks/docz-mdd-split.sh" /abs/path/to/file.md
   ```

3. **Say which file opened.** One line.

The script keeps one viewer pane per Claude pane, so opening another document
replaces the last one. It does nothing outside Rex or when `mdd` is not
installed; if nothing opens, say so and name the likely cause.

New docz documents open by themselves: a hook in `.claude/settings.json`
runs the same script after every `docz create`.
