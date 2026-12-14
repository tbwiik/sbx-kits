#!/usr/bin/env bash
# Checks inside a sandbox that each kit works end to end. Run it in a
# sandbox composed of the kits to check, from the workspace, with the kit
# names as arguments (by default every kit in this checkout). The smoke test
# runs it in a fresh sandbox. Network checks need the `github` secret.
#
# Startup hooks run alongside sbx exec, so checks on their results are
# retried for a while.
set -uo pipefail

failures=0
log=$(mktemp)
scratch=$(mktemp -d)
trap 'rm -rf "$log" "$scratch"' EXIT

check() {
  local description=$1
  shift
  if "$@" >"$log" 2>&1; then
    printf 'ok    %s\n' "$description"
  else
    printf 'FAIL  %s\n' "$description"
    sed 's/^/      /' "$log"
    failures=$((failures + 1))
  fi
}

# Retries a command for up to 60 seconds.
eventually() {
  local deadline=$((SECONDS + 60))
  until "$@"; do
    [ "$SECONDS" -lt "$deadline" ] || return 1
    sleep 2
  done
}

lists() {
  case ",$1," in *",$2,"*) ;; *) echo "'$2' is missing from '$1'"; return 1 ;; esac
}

check_github_https() {
  rewrites() {
    git config --get-all url.https://github.com/.insteadOf | grep -qx 'git@github.com:' &&
      git config --get-all url.https://github.com/.insteadOf | grep -qx 'ssh://git@github.com/'
  }
  check "SSH GitHub URLs are rewritten to HTTPS" eventually rewrites
  check "git reaches GitHub through an SSH URL" \
    git ls-remote git@github.com:octocat/Hello-World.git HEAD
  check "gh is authenticated" gh api user --jq .login
  check "git identity is set" sh -c 'git config user.name && git config user.email'
}

mcp_get_me() {
  local line
  coproc MCP { sbx-github-mcp-server stdio 2>/dev/null; }
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"sbx-kits-verify","version":"0"}}}' >&"${MCP[1]}"
  read -r -t 30 line <&"${MCP[0]}" || { echo "no reply to initialize"; return 1; }
  printf '%s\n' \
    '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
    '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"get_me","arguments":{}}}' >&"${MCP[1]}"
  while read -r -t 30 line <&"${MCP[0]}"; do
    if jq -e '.id == 2' >/dev/null <<<"$line"; then
      kill "$MCP_PID" 2>/dev/null
      jq -e '.result and (.result.isError | not)' <<<"$line" >/dev/null || { echo "$line"; return 1; }
      return 0
    fi
  done
  kill "$MCP_PID" 2>/dev/null
  echo "no reply to get_me"
  return 1
}

check_github_mcp() {
  registered() {
    jq -e '.mcpServers["github-mcp-server"].command == "/usr/local/bin/sbx-github-mcp-server"' \
      "$HOME/.copilot/mcp-config.json" >/dev/null
  }
  check "the GitHub MCP server is registered with Copilot CLI" eventually registered
  check "the GitHub MCP server answers get_me" mcp_get_me
}

check_copilot_instructions() {
  check "Copilot CLI's instructions file holds kit guidance" \
    grep -q 'sbx:kit-inline:' "$HOME/.copilot/copilot-instructions.md"
}

check_uv() {
  check "uv runs" uv --version
  check "the virtualenv is outside the workspace" \
    test "${UV_PROJECT_ENVIRONMENT:-}" = /home/agent/.venv
  check "uv installs a managed Python" uv run --no-project python -c 'print("ok")'
}

blocked_commit() (
  repo=$scratch/pre-commit
  git init -q "$repo" && cd "$repo" || exit 1
  cat >.pre-commit-config.yaml <<'EOF'
repos:
  - repo: local
    hooks:
      - id: sbx-kits-verify
        name: sbx-kits-verify
        language: fail
        entry: the hook ran
        files: .
EOF
  git add .pre-commit-config.yaml
  if git -c user.name=verify -c user.email=verify@example.com commit -q -m test; then
    echo "the commit went through, so the hook did not run"
    exit 1
  fi
)

check_pre_commit() {
  hooks_path() {
    test "$(git config core.hooksPath)" = /usr/local/share/sbx-pre-commit/hooks
  }
  kit_release() {
    local version
    version=$(sed -n 's/.*pre-commit@\([0-9.]*\).*/\1/p' /usr/local/bin/pre-commit) &&
      pre-commit --version | grep -qx "pre-commit $version"
  }
  check "git uses the kit's hooks" eventually hooks_path
  check "pre-commit runs the kit's release" kit_release
  check "a failing hook blocks a commit" blocked_commit
}

check_qt() {
  check "Qt uses its offscreen platform" test "${QT_QPA_PLATFORM:-}" = offscreen
  check "PyQt6 starts an application" sh -c "uv run --no-project --with PyQt6 python -c \
    'from PyQt6.QtWidgets import QApplication; print(QApplication([]).platformName())' \
    | grep -qx offscreen"
}

check_ert() {
  # A new login shell each time, since a shell reads the addresses when it
  # starts.
  no_proxy_lists_sandbox() {
    bash -lc 'case ",${NO_PROXY:-}," in
      *",$(cat /proc/sys/kernel/hostname),"*) ;;
      *) echo "NO_PROXY=${NO_PROXY:-}"; exit 1 ;;
    esac'
  }
  check "the actionlint hook is skipped" lists "${SKIP:-}" actionlint
  check "NO_PROXY lists the sandbox's hostname" eventually no_proxy_lists_sandbox
  if grep -qx 'name = "ert"' pyproject.toml 2>/dev/null; then
    check "an ert GUI test passes" sh -c 'uv sync --all-groups &&
      uv run pytest tests/ert/ui_tests/gui/test_export_dialog.py'
  else
    echo "skip  an ert GUI test passes (the workspace is not an ert checkout)"
  fi
}

kits=("$@")
if [ "${#kits[@]}" -eq 0 ]; then
  for descriptor in "$(dirname "$0")"/../*/*.yaml; do
    kit=$(basename "$(dirname "$descriptor")")
    [ "$(basename "$descriptor")" = "$kit.yaml" ] && kits+=("$kit")
  done
fi

for kit in "${kits[@]}"; do
  echo "== $kit"
  case $kit in
    github-https) check_github_https ;;
    github-mcp) check_github_mcp ;;
    copilot-instructions) check_copilot_instructions ;;
    uv) check_uv ;;
    pre-commit) check_pre_commit ;;
    qt) check_qt ;;
    ert) check_ert ;;
    *) echo "unknown kit: $kit" >&2; exit 2 ;;
  esac
done

[ "$failures" -eq 0 ] || { echo "$failures check(s) failed"; exit 1; }
echo "all checks passed"
