# Running in a Claude cloud session

These rules describe this environment. Where a skill, AGENTS.md or CLAUDE.md says otherwise, they win here only.

- **No worktrees.** The session already works at the repo root on its own branch. Skip any step that creates, enters or cleans a worktree (`EnterWorktree`, `git worktree`); do the rest of the step on the current branch.
- **GitHub: REST and the GitHub MCP.** GraphQL is refused, so `gh pr …`, `gh search …`, `gh repo view` and `gh api graphql` fail with HTTP 403. `gh auth status` calls the token invalid although REST works: ignore that warning. `gh run …` and `git push` to a non-default branch work. Use these instead:
  - PR metadata, `mergeable`, labels: `gh api repos/{owner}/{repo}/pulls/<n>`. Reviews: `pulls/<n>/reviews`. PR conversation: `issues/<n>/comments`.
  - Searching PRs by key: `gh api "search/issues?q=<KEY>+repo:{owner}/{repo}+is:pr"`.
  - CI: `gh api --paginate repos/{owner}/{repo}/commits/<head sha>/check-runs` for check-runs, plus `commits/<head sha>/status` for commit statuses. Required checks can be either kind: take them from the rulesets, `rules/branches/<base>`, and from classic protection, `protection.required_status_checks.contexts` of `branches/<base>` (absent when the token can't see it: rely on the rulesets then).
  - Review threads: the GitHub MCP's `pull_request_read` with `get_review_comments` gives thread ids (`PRRT_…`), resolved state and comment bodies in one call.
  - Writes go through the GitHub MCP: `create_pull_request`, `update_pull_request`, `add_issue_comment`, `add_reply_to_pull_request_comment` (numeric comment id), `resolve_review_thread` (`PRRT_…` id).
  - Waiting on CI: poll both CI calls above every minute until every check-run is `completed` and every required check has appeared and finished, within the skill's timeout, then read their conclusions. Right after a push both lists can be empty: keep polling, and report "no CI started" only after 5 minutes with nothing. A wait built on `gh pr checks` burns its whole timeout here.
- **Connector tool names.** A skill naming `mcp__claude_ai_Atlassian__<tool>` means the same-named `mcp__Atlassian__<tool>` tool; one naming `mcp__claude_ai_github_mcp__<tool>` means the same-named `mcp__github__<tool>` tool.
- **Node, pnpm and `dist/`.** The setup hook puts the Node major `.nvmrc` pins on PATH, installs the pnpm `packageManager` pins, runs `pnpm install --frozen-lockfile` and `pnpm build:pkg`. Skip the `pnpm build:pkg` that AGENTS.md asks for after `pnpm i` unless you changed a package since.
- **Setup log:** `/tmp/cloud-setup.log`. Read it first when a tool or system library is missing.
- **Leave the setup better than you found it.** When you work around a cloud limit, fix it in `.claude/cloud/` in its own `chore(cloud): …` commit, then keep going. Only for gaps the cloud has and a local machine doesn't, and never to get around a missing credential.
