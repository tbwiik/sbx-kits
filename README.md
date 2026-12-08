# sbx-kits

Mixin kits for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`)
that make coding agents (tested with GitHub Copilot CLI) work well on Python
projects hosted on GitHub, such as [equinor/ert](https://github.com/equinor/ert).

| Kit | What it does |
| --- | --- |
| [`github-https`](github-https/github-https.yaml) | Rewrites SSH GitHub remotes (`git@github.com:…`, `ssh://git@github.com/…`) to HTTPS inside the sandbox, sets `gh` to HTTPS, allows the GitHub hosts, passes through your git identity, and tells the agent how GitHub access is scoped. Your host keeps using SSH. |
| [`uv`](uv/uv.yaml) | Installs `uv`/`uvx`, allows PyPI and the hosts uv downloads Python from, and keeps the project virtualenv out of the workspace (`UV_PROJECT_ENVIRONMENT=/home/agent/.venv`), so your host `.venv` is untouched. |
| [`pre-commit`](pre-commit/pre-commit.yaml) | Runs the repository's pre-commit hooks on `git commit` and `git push` in every repository in the sandbox, without writing to the workspace's `.git/hooks` (they belong to your host checkout). Puts `pre-commit` and `ruff` on PATH; `ruff` runs at the version pinned for the repository's `ruff-pre-commit` hook. Hook environments are installed in the background when the sandbox starts. Needs the `uv` kit. |
| [`ert`](ert/ert.yaml) | Installs the system libraries PyQt6 needs (GLib, GL/EGL, xkbcommon, D-Bus, fontconfig) with apt when the sandbox is created, sets `QT_QPA_PLATFORM=offscreen`, adds the sandbox's own hostname and IP to `NO_PROXY` so ert can reach its local storage server, allows the Go download hosts ert's `actionlint` pre-commit hook needs, and tells the agent how to run ert's tests. Without it, ert's tests fail at startup because Qt cannot load. |

SSH is blocked in sandboxes, which is why the `github-https` kit exists. If your
remotes already use HTTPS, the rewrite does nothing.

## Requirements

- `sbx` 0.45 or newer (tested with 0.55), logged in with `sbx login`.
- A GitHub account. Forking the repositories you work on is recommended.

## Setup

### 1. Create a fine-grained personal access token

The sandbox proxy injects this token into every request to GitHub; the agent
never sees it. Scoping it keeps the agent limited to your own fork.

On GitHub: **Settings → Developer settings → Personal access tokens →
Fine-grained tokens → Generate new token**.

- **Resource owner:** your user account.
- **Repository access:** *Only select repositories*, e.g. `<you>/ert`.
- **Repository permissions:**
  - Contents: Read and write
  - Pull requests: Read and write
  - Actions: Read-only (lets the agent read CI logs)
  - Workflows: Read and write, only if the agent should edit `.github/workflows`
  - Issues: Read and write, optional
- **Account permissions:**
  - Copilot Requests: Read-only. **Required for Copilot CLI**: Copilot checks
    the token sent to `api.github.com`, and without this permission it fails
    with `401 … does not have "Copilot Requests" permission`. It grants Copilot
    usage only, not repository access.

With this token the agent can push to your fork and open PRs there. It can read
public upstream repositories (e.g. `equinor/ert`) but cannot push, comment or
open PRs on them; you open upstream PRs yourself.

### 2. Store the token in sbx

```sh
sbx secret ls                    # check for existing github secrets
sbx secret rm github -f          # remove an old global one, if present
sbx secret set github            # paste the token when prompted
```

Sandbox-scoped secrets override the global one. Remove any you find in
`sbx secret ls` with `sbx secret rm github --sandbox <name> -f`.

**Copilot Business/Enterprise only:** if Copilot returns 401 errors from
`api.business.githubcopilot.com`, add a secret for that host that reuses your
host `gh` login:

```sh
sbx secret set-custom \
  --host api.business.githubcopilot.com \
  --env COPILOT_GITHUB_TOKEN \
  --placeholder gho_sbxplaceholder000000000000000000000 \
  --command 'gh auth token'
```

### 3. Allow this repository as a kit source

By default sbx only loads remote kits from `docker.io/` and `dhi.io/`. Add this
repository to the allowlist, keeping your existing entries
(`sbx settings get kit.allowedSources`):

```sh
sbx settings set kit.allowedSources '["docker.io/","dhi.io/","github.com/tbwiik/sbx-kits"]'
```

Alternatively, clone the repository and pass local paths instead, e.g.
`--kit ../sbx-kits/uv`. Local paths must start with `./` or `../`.

### 4. Create the sandbox

Run from your project checkout:

```sh
cd path/to/ert
sbx run copilot \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.1&dir=github-https" \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.1&dir=uv" \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.1&dir=pre-commit" \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.1&dir=ert"
```

The `ert` kit is only needed for ert (or other PyQt6 projects). Its apt install
adds about 30 seconds to sandbox creation.

- Add `--name <name>` to choose the sandbox name.
- Add `--clone` to give the agent a private clone instead of a read-write mount
  of your checkout.
- Other agents (e.g. `claude`) work too; the agent instructions are written to
  Copilot CLI's instructions file, though.

Kits are applied when a sandbox is created. To use them with an existing
sandbox, recreate it (`sbx rm <name>`). `sbx kit add <name> <kit>` applies
the git and network setup but not the agent instructions.

### 5. Verify

Inside the sandbox:

```sh
gh api user --jq .login                       # your login
git remote -v                                 # https:// URLs
git push --dry-run origin HEAD:sbx-test       # succeeds for your fork
uv --version
uv sync --all-groups && uv run pytest -x ...
echo "$QT_QPA_PLATFORM"                       # offscreen (ert kit)
uv run pytest tests/ert/ui_tests/gui/test_export_dialog.py  # Qt works
git config core.hooksPath                     # /usr/local/share/sbx-pre-commit/hooks
ruff --version                                # version pinned in .pre-commit-config.yaml
pre-commit run --files <files>
```

## Options

The `uv` kit takes arguments:

```sh
--kit-arg uv.version=0.13.12                       # uv release (default 0.13.12)
--kit-arg uv.projectEnvironment=/home/agent/.venv  # virtualenv location
```

The `pre-commit` kit takes:

```sh
--kit-arg pre-commit.version=4.7.0                 # used when the project venv has no pre-commit
```

The `ert` kit takes:

```sh
--kit-arg ert.qtPlatform=offscreen                 # QT_QPA_PLATFORM (default offscreen)
```

## Known limitations

- **Linux arm64 wheels:** on Apple Silicon the sandbox is linux/aarch64. A
  locked dependency without a wheel for that platform makes
  `uv sync --locked` fail. For example, ert needs `graphite-maps>=0.0.13`.
- **Conflicting guidance:** sbx adds its own agent guidance, which encourages
  pushing and opening PRs across forks. This kit's instructions tell the agent to
  keep upstream read-only, and the token enforces that either way.
- **Copilot "Connected Connectors could not be loaded":** a harmless startup
  warning with a fork-scoped token. MCP servers, including the GitHub MCP
  server, still work.
- **Qt/GUI tests** need the `ert` kit: the sandbox base image (Debian) ships
  none of the libraries Qt loads. The package list is maintained in the kit
  rather than taken from ert's CI, because GitHub's Ubuntu runners already
  ship most of these libraries and ert's CI installs only `libegl1`.
- **Repository hooks in `.git/hooks`** do not run inside the sandbox: the
  `pre-commit` kit sets `core.hooksPath` in the sandbox's git config, so git
  uses the kit's `pre-commit` and `pre-push` hooks instead. Hooks installed
  by `pre-commit install` on the host are replaced by equivalents; others,
  such as Git LFS hooks, are skipped. A repository that sets `core.hooksPath`
  itself keeps its own hooks, and the kit's hooks do not run there.
- **First commit after creating a sandbox** may wait for hook environments
  that are still being installed in the background (a few minutes for ert,
  including a Go toolchain for `actionlint`). Progress is logged to
  `/tmp/sbx-pre-commit-install-hooks.log`.
- **ert storage server behind the proxy:** sbx sends HTTP(S) through a proxy
  and only exempts `localhost`. ert's client reaches its local storage server
  by the sandbox's hostname and IP, so without the `ert` kit those requests hit
  the proxy and fail ("None of the URLs provided for the ert storage server
  worked"). The kit adds just those addresses to `NO_PROXY` for bash commands.
  This opens no outside access: sbx blocks direct connections that the network
  policy does not allow.
