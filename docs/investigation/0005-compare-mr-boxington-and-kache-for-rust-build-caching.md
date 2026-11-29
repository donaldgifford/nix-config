---
id: INV-0005
title: "Compare mr boxington and kache for Rust build caching"
status: In Progress
author: Donald Gifford
created: 2026-11-29
---

<!-- markdownlint-disable-file MD025 MD041 -->

# INV-0005: Compare mr boxington and kache for Rust build caching

<!--toc:start-->
<!-- markdownlint-capture -->
<!-- markdownlint-disable MD013 -->
- [Question](#question)
- [Hypothesis](#hypothesis)
- [Context](#context)
- [Approach](#approach)
- [Environment](#environment)
- [Findings](#findings)
  - [The two tools do the same job in the same way](#the-two-tools-do-the-same-job-in-the-same-way)
  - [mr boxington needs two lines of mise config](#mr-boxington-needs-two-lines-of-mise-config)
  - [kache needs a daemon and more wiring](#kache-needs-a-daemon-and-more-wiring)
  - [Trial: mr boxington on scratch clones of rondo](#trial-mr-boxington-on-scratch-clones-of-rondo)
  - [A global setting does not reach a project that pins its own Rust](#a-global-setting-does-not-reach-a-project-that-pins-its-own-rust)
  - [Neither tool speaks the Bazel remote cache protocol](#neither-tool-speaks-the-bazel-remote-cache-protocol)
  - [The homelab already has a Bazel cache, and Rust under Bazel would use it](#the-homelab-already-has-a-bazel-cache-and-rust-under-bazel-would-use-it)
  - [A shared Cargo cache on the homelab is possible with either](#a-shared-cargo-cache-on-the-homelab-is-possible-with-either)
- [Conclusion](#conclusion)
- [Recommendation](#recommendation)
- [References](#references)
<!-- markdownlint-restore -->
<!--toc:end-->

<!--docz:question:start-->
## Question

Is mr boxington (`mbx`) easier than kache to adopt in this setup?

A second question: does either one speak the Bazel remote cache protocol, so
that it could share a cache server on the homelab?

<!--docz:question:end-->

<!--docz:hypothesis:start-->
## Hypothesis

mr boxington is the easier one, because it comes from the author of mise and
this setup already installs Rust through mise.

<!--docz:hypothesis:end-->

<!--docz:context:start-->
## Context

Both tools cache Rust compiler output so that a second checkout or worktree of
a repo does not rebuild its dependencies. Work here happens in many git
worktrees, which is the case both tools are built for.

The Mac has no Rust build caching today. Rust 1.93.1 comes from the global
mise config, there is no `~/.cargo/config.toml`, and no compiler wrapper is
set.

The Bazel question is about the `homelab` repo. It builds Go with Bazel and
has no Rust yet.

**Triggered by:** interest in the two tools; no failing build behind it

<!--docz:context:end-->

<!--docz:approach:start-->
## Approach

1. Read each project's docs from its repository at HEAD.
2. Check how Rust is set up in this repo, and what mise, Homebrew and the
   pinned nixpkgs offer for each tool.
3. Read the `homelab` repo's Bazel config and its cache deployment.
4. Build scratch clones of `rondo` with and without mr boxington.

<!--docz:approach:end-->

<!--docz:environment:start-->
## Environment

| Component | Version / Value |
| --------- | --------------- |
| mr boxington | v1.31.0, released 2026-11-24 |
| kache | v2.4.0, released 2026-11-26 |
| mise | 2026.10.17 |
| Rust and Cargo | 1.93.1, from mise |
| nixpkgs | `e62746b`, the rev pinned in `flake.lock` |
| Homelab Bazel | 9.2.0, with bazel-remote v2.6.2 as the cache |
| macOS | Apple Silicon |

<!--docz:environment:end-->

<!--docz:findings:start-->
## Findings

### The two tools do the same job in the same way

Both wrap `rustc`, cache one compiler invocation at a time in a
content-addressed store, and make keys independent of the checkout path. Both
restore outputs as APFS clones, so a second worktree costs little disk. Both
also cache `build.rs` runs and C and C++ object files.

| | mr boxington | kache |
| --- | --- | --- |
| Repo created | 2026-08-20 | 2026-02-15 |
| Stars | 846 | 1,746 |
| License | MIT | Apache-2.0 |
| Background service | None | Per-user daemon under launchd |
| Cache directory | `~/Library/Caches/mbx` | `~/Library/Caches/kache` |
| Default size | 5% of the disk for the store, plus budgets for targets | 5% of the disk, 5 to 100 GiB |

Both release every few days. kache is in effect one author's project.

### mr boxington needs two lines of mise config

mise has a built-in option for it, which needs mise 2026.9.2 or newer. This
machine has 2026.10.17.

```toml
[tools]
rust = { version = "1.93.1", mr_boxington = true }
mr-boxington = "latest"
```

With that option mise wraps Cargo itself. `mbx setup` is not needed, no shell
file is edited, and nothing is written to `~/.cargo/config.toml`. The lines
would go in `config/mise/conf.d/global.toml`, next to the Rust pin that is
already there.

Things it does on the machine that are worth knowing first:

- **It replaces `target/` with a symlink.** Each checkout's `target` becomes a
  link into the cache directory, and an existing `target/` is moved there on
  the first build. `target.views = false` turns this off.
- **It adds a line to `.git/info/exclude`** in each checkout.
- **rust-analyzer is not wired up** by the mise option. That needs
  `mbx setup`, which edits the rust-analyzer user config.
- **It cannot run next to sccache.** If `RUSTC_WRAPPER` is already set it
  caches nothing. Nothing sets it here.
- **Its config file** is `~/.config/mbx/config.toml`. Unknown keys are errors.
  The docs give a recipe to evict `.claude/worktrees` targets first.

It is not in nixpkgs or Homebrew. The project ships its own flake.

### kache needs a daemon and more wiring

There are two ways to set it up, and neither fits as cleanly.

- **`kache init`** edits the Cargo config, adds lines to the shell startup
  file, creates a directory of compiler shims, and installs a launchd agent.
  Home Manager owns the shell files here, so this would fight it.
- **The nix-darwin module** (`services.kache`, from the project's flake) is
  declarative. It installs the package, writes `/etc/kache/config.toml`, sets
  `RUSTC_WRAPPER` system-wide and creates the launchd agent. It needs a new
  flake input. Its option descriptions are out of date with the docs.

Other points:

- **The pinned nixpkgs has kache 1.2.2.** The current release is 2.4.0, so
  nixpkgs is a major version behind.
- **Homebrew** has it only in the project's own tap, which would need a
  `trusted: true` entry in `darwin.nix`.
- **mise** can install the binary through the `github:` backend, but that
  does none of the wiring.
- **mise's compiler shims on `PATH` make kache skip C and C++ caching.** That
  is this setup.
- **The daemon rewrites files in `target/` directories** when idle and
  removes target directories whose workspace was deleted.

### Trial: mr boxington on scratch clones of `rondo`

`rondo` is a Cargo workspace with 226 locked crates and about 13,000 lines of
Rust. The trial used fresh clones under `/tmp`, with mr boxington 1.31.0
enabled in each clone's own `mise.toml`. One run each, so the times are rough.

| Build | Wall time | Cache result |
| --- | --- | --- |
| Plain Cargo, cold | 6s | none |
| mr boxington, first clone | 6s | 325.8 MiB stored |
| mr boxington, second clone | 1s | 158 hits, 0 misses |
| mr boxington, second clone after a one-line edit | 2s | not recorded |

- **It works with no setup beyond the two lines.** `cargo` resolved to mise's
  wrapper and the cache summary printed after each build.
- **No overhead on a cold build** at this size.
- **The saving is small here because the build is small.** mr boxington
  reports 34s of compiler time avoided, which is 5s of wall time on this
  machine. A larger project would show more.
- **`target/` became a symlink** into `~/Library/Caches/mbx/targets`, as the
  docs say. Nothing was added to `.git/info/exclude` in these clones.
- **Disk:** two clones used 834.5 MiB of managed targets plus a 325.9 MiB
  shared store. Plain Cargo's one `target/` was 499 MiB.
- **Cache files are read-only.** Deleting the cache directory by hand needs
  `chmod -R u+w` first; `mbx clean` is the intended way.

### A global setting does not reach a project that pins its own Rust

The switch is an option on the `rust` tool entry. A project `mise.toml` with
its own `rust` line replaces the global entry, option included. Tested with a
stand-in global config:

| Project `mise.toml` | Rust used | Wrapped by mr boxington |
| --- | --- | --- |
| Pins `rust = "1.92"` | 1.92.0, from the project | No |
| No `rust` line | 1.93.1, from global | Yes |

`rondo` pins its own Rust, so it needs the option in its own `mise.toml`.
The cache is also keyed by toolchain, so builds on 1.92 and 1.93.1 do not
share entries.

### Neither tool speaks the Bazel remote cache protocol

Neither project's docs mention Bazel, Buck2 or the Remote Execution API.

| | mr boxington | kache |
| --- | --- | --- |
| Remote backends | Its own HTTP server, S3, GitHub Actions cache | S3, GCS, a mounted directory, an OCI registry |
| Self-hosted server | `mbx-cache`: container image and Helm chart | None; it uses object storage directly |
| Works with bazel-remote | No | No |

### The homelab already has a Bazel cache, and Rust under Bazel would use it

The `homelab` repo runs bazel-remote v2.6.2 at `bazel-cache.fartlab.dev`.
Laptops read from it with `--config=dev`; only CI on `main` writes.

If Rust were added to that repo and built with Bazel's `rules_rust`, its
outputs would go to that cache with no new server. Neither tool here would be
involved. They matter only for Rust built with plain Cargo.

### A shared Cargo cache on the homelab is possible with either

The homelab has Garage for S3 storage. It already backs the Go module proxy
and the container registry.

- **kache** would point straight at a Garage bucket. The docs name MinIO, not
  Garage, so this is untested. Remote objects are never pruned by kache; the
  bucket needs a lifecycle rule.
- **mr boxington** could use the same bucket, or its own server. The server
  needs Postgres to keep its metadata across restarts.
- **Both refuse casual writes.** By default only CI on a protected branch can
  publish. mr boxington also refuses plain `http://` except on loopback, so
  the endpoint needs TLS.

A shared cache matters much less than the local one. The gain between
worktrees on one machine needs no server.

<!--docz:findings:end-->

<!--docz:conclusion:start-->
## Conclusion

The hypothesis held. Both tools would work, and they are close on what they
cache. The difference is the setup: mr boxington is two lines in a file this
repo already manages, with no daemon. kache needs a new flake input or a
trusted tap, a launchd agent, and a system-wide wrapper variable.

On the second question, neither supports Bazel. That costs nothing, because
Rust under Bazel would use the cache the homelab already runs.

mr boxington was then tried on one small project and worked as documented.
kache was not installed, so its side of the comparison is from its docs.

**Answer:** Yes. mr boxington is the easier one to adopt here.

<!--docz:conclusion:end-->

<!--docz:recommendation:start-->
## Recommendation

Use mr boxington, turned on globally, and add it to Rust projects that pin
their own toolchain as they come up. Leave the shared cache until a Rust
project needs it.

- [x] Enable it in `config/mise/conf.d/global.toml`: `mr_boxington = true` on
      the `rust` entry, and `mr-boxington` pinned to 1.31.0.
- [ ] Add the same two lines to `rondo`'s `mise.toml`, and to other Rust
      projects with their own `rust` pin.
- [ ] Use it on real work for a while, then check `mbx stats`.
- [ ] Decide on the `target/` symlink: keep it, or set `target.views = false`
      in `~/.config/mbx/config.toml`.
- [ ] Run `mbx setup` only if rust-analyzer should use the cache. It edits
      the rust-analyzer user config.

Deferred:

| Item | Revisit when |
| --- | --- |
| A shared Cargo cache on the homelab (Garage bucket or `mbx-cache`) | A Rust project builds in CI there with plain Cargo |
| Rust in the `homelab` repo under Bazel | There is a reason to add Rust; use `rules_rust` and the existing cache |
| Compare mr boxington with Bazel's `rules_rust` on the same project | The homelab has a Rust project |
| kache | mr boxington fails the trial |

<!--docz:recommendation:end-->

<!--docz:references:start-->
## References

- [mr boxington docs](https://mr-boxington.jdx.dev/)
- [mr boxington repository](https://github.com/jdx/mr-boxington)
- [mbx-cache server](https://github.com/jdx/mr-boxington-cache)
- [kache repository](https://github.com/kunobi-ninja/kache)
- [bazel-remote](https://github.com/buchgr/bazel-remote)
- [config/mise/conf.d/global.toml](../../config/mise/conf.d/global.toml)

<!--docz:references:end-->
