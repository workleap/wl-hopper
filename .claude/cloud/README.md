# Claude cloud sessions

The `SessionStart` hook in `.claude/settings.json` runs `session-setup.sh` in cloud sessions only (`CLAUDE_CODE_REMOTE=true`); on a developer machine it exits at once. Use the **Workleap POC - Cloud (shared)** environment. Which skills work there: [wl-hopper in the Claude cloud](https://claude.ai/artifact/CJEbewGpzbKesUthBFmVsx).

| File               | Role                                                                                                                                                                                                                                                              |
| ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `session-setup.sh` | Puts the Node major `.nvmrc` pins on PATH when the image has another one, installs the pnpm `packageManager` pins, runs `pnpm install --frozen-lockfile` and `pnpm build:pkg`, loads `env`. Logs to `/tmp/cloud-setup.log` and always exits 0.                  |
| `env`              | Variables for the commands Claude runs, committed. Not read by Claude Code itself: its own settings go in the `env` block of `.claude/settings.json` (see _Subagent depth_). Empty by default: add one only when a cloud session fails without it. Never a secret. |
| `overrides.md`     | Cloud-only rules injected into the session's context: no worktrees, GitHub over REST, connector names, what the hook already ran. Skills stay unchanged.                                                                                                         |

## Adding a tool

Install it in `session-setup.sh` only if every session needs it before any work, and skip it when already present. A tool one workflow needs belongs in that skill as an on-demand step.

## Subagent depth

`.claude/settings.json` sets `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=3` in its `env` block for the cloud's sake. The cloud launcher starts every session with this variable at `1`, so a subagent gets no `Agent` tool and can't dispatch its own subagents. Setting it on the cloud environment has no effect: as of 2026-11-27 the environment's variables don't reach the container. Claude Code applies its settings' `env` at startup, over the launcher's value. Locally 3 is already the default, so the line changes nothing there. Remove it once a cloud session shows `printenv CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` at 3 without it.

## Known gaps

- The hook runs only at session start, `/clear` and compaction, from the branch the session started on. Checking out a branch with different setup mid-session doesn't rerun it: run `CLAUDE_CODE_REMOTE=true bash .claude/cloud/session-setup.sh` by hand, which leaves later commands on the image's Node 22 unless you add `/root/.local/node-v*/bin` to `PATH`.
- The GitHub MCP has no tool to resolve a review thread: a session replies and leaves resolving to a person.
- The Figma MCP server needs authentication, which a cloud session can't complete. The `hopper` MCP server works.
