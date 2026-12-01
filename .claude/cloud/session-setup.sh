#!/usr/bin/env bash
# SessionStart hook for Claude cloud sessions only (gated on CLAUDE_CODE_REMOTE in .claude/settings.json).
# Stdout carries only the hook's JSON, which Claude reads as context; everything else goes to the log so a failed install never blocks the session.
set -uo pipefail

LOG=/tmp/cloud-setup.log
exec 3>&1 >>"$LOG" 2>&1
echo "== $(date -u +%FT%TZ) cloud session setup"

REPO="${CLAUDE_PROJECT_DIR:-$(pwd)}"
CLOUD="$REPO/.claude/cloud"

# Reaches the session's Bash commands only: Claude Code sources CLAUDE_ENV_FILE before each one.
persist() {
  [ -n "${CLAUDE_ENV_FILE:-}" ] && printf 'export %s=%q\n' "$1" "$2" >>"$CLAUDE_ENV_FILE"
}

# Reaches the session's Bash commands: the variables in .claude/cloud/env.
load_env() {
  local key value
  while IFS='=' read -r key value; do
    export "$key=$value"
    persist "$key" "$value"
  done < <(grep -Ev '^[[:space:]]*(#|$)' "$CLOUD/env" | tr -d '\r')
}

# Reaches the session's Bash commands: the Node major .nvmrc pins, at its newest release,
# checked against nodejs.org's published SHASUMS256.
install_node() {
  local want have version tarball dir
  want=$(tr -d '\r[:space:]v' <"$REPO/.nvmrc")
  have=$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)
  if [ "$have" = "$want" ]; then
    echo "node $(node -v) already matches .nvmrc ($want)"
    return 0
  fi
  version=$(curl -fsSL https://nodejs.org/dist/index.json \
    | jq -r --arg m "v$want." '[.[] | select(.version | startswith($m))][0].version' | tr -d '\r')
  [ -n "$version" ] && [ "$version" != null ] || { echo "could not resolve Node $want"; return 0; }
  dir="$HOME/.local/node-$version"
  if [ ! -x "$dir/bin/node" ]; then
    tarball="node-$version-linux-x64.tar.xz"
    (cd /tmp \
      && curl -fsSLO "https://nodejs.org/dist/$version/$tarball" \
      && curl -fsSL "https://nodejs.org/dist/$version/SHASUMS256.txt" | grep " $tarball\$" | sha256sum -c - \
      && mkdir -p "$dir" && tar -xJf "$tarball" -C "$dir" --strip-components=1) \
      || { echo "node $version install failed"; return 0; }
  fi
  export PATH="$dir/bin:$PATH"
  # Written raw, not through persist(), so $PATH expands when the file is sourced.
  [ -n "${CLAUDE_ENV_FILE:-}" ] && printf 'export PATH="%s/bin:$PATH"\n' "$dir" >>"$CLAUDE_ENV_FILE"
  echo "node $(node -v) installed in $dir"
}

# Reaches the session's Bash commands: pnpm at the version packageManager pins.
# Node 25+ no longer bundles corepack, so install it with the npm that ships with Node.
install_pnpm() {
  local want
  want=$(jq -r '.packageManager | ltrimstr("pnpm@") | split("+")[0]' "$REPO/package.json" | tr -d '\r')
  if [ "$(pnpm --version 2>/dev/null)" = "$want" ]; then
    echo "pnpm $want already installed"
    return 0
  fi
  npm install -g "pnpm@$want" || echo "pnpm $want install failed"
}

# Reaches the session's Bash commands: node_modules (the format-on-edit hook needs oxfmt from it),
# and the packages' dist/, which Storybook, the docs site and apps/samples/basic import CSS from.
install_deps() {
  (cd "$REPO" && pnpm install --frozen-lockfile) || { echo "pnpm install failed"; return 0; }
  (cd "$REPO" && pnpm build:pkg) || echo "pnpm build:pkg failed"
}

load_env
start=$SECONDS; install_node; echo "-- node: $((SECONDS - start)) s"
start=$SECONDS; install_pnpm; echo "-- pnpm: $((SECONDS - start)) s"
start=$SECONDS; install_deps; echo "-- deps+build: $((SECONDS - start)) s"

# Reaches Claude: the cloud-only rules.
jq -Rs '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: .}}' <"$CLOUD/overrides.md" >&3
exit 0
