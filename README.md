# sbx-kits

Mixin kits for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`)
that make coding agents (tested with GitHub Copilot CLI) work well on Python
projects hosted on GitHub, such as [equinor/ert](https://github.com/equinor/ert).

| Kit | What it does |
| --- | --- |
| [`github-https`](github-https/github-https.yaml) | Rewrites SSH GitHub remotes (`git@github.com:…`, `ssh://git@github.com/…`) to HTTPS inside the sandbox, allows `github.com` and `api.github.com`, passes through your git identity, and tells the agent how GitHub access is scoped. Your host keeps using SSH. It also names the file Copilot CLI reads instructions from, so the other kits' guidance reaches the agent only when this kit is included. |
| [`uv`](uv/uv.yaml) | Installs `uv`/`uvx`, allows PyPI and the host uv downloads Python from, and keeps the project virtualenv out of the workspace (`UV_PROJECT_ENVIRONMENT=/home/agent/.venv`), so your host `.venv` is untouched. |
| [`pre-commit`](pre-commit/pre-commit.yaml) | Runs the repository's pre-commit hooks on `git commit` in every repository in the sandbox, without writing to the workspace's `.git/hooks` (they belong to your host checkout), and puts `pre-commit` on PATH. Needs the `uv` kit. |
| [`ert`](ert/ert.yaml) | Ships the system libraries PyQt6 needs and a font, sets `QT_QPA_PLATFORM=offscreen`, adds the sandbox's own hostname and IP to `NO_PROXY` so ert can reach its local storage server, skips ert's `actionlint` pre-commit hook, and tells the agent how to run ert's tests. Without it, ert's tests fail at startup because Qt cannot load. |

SSH is blocked in sandboxes, which is why the `github-https` kit exists. If your
remotes already use HTTPS, the rewrite does nothing.

## TL;DR

1. Create two fine-grained GitHub tokens
   ([details](#1-create-fine-grained-personal-access-tokens)): one owned by
   your account with only the Copilot Requests permission, and one for the
   repositories the agent works on, with Contents and Pull requests
   read/write.
2. Store them, allow this repository as a kit source, and start the sandbox
   from your ert checkout:

```sh
sbx secret set copilot           # paste the Copilot token
sbx secret set github            # paste the repository token
sbx settings set kit.allowedSources '["docker.io/","dhi.io/","github.com/tbwiik/sbx-kits"]'

cd path/to/ert
sbx run copilot \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.2&dir=github-https" \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.2&dir=uv" \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.2&dir=pre-commit" \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.2&dir=ert"
```

The settings command replaces the list, so add any sources you already
allow. The sections below explain each step.

## Requirements

- `sbx` 0.51 or newer (tested with 0.55), logged in with `sbx login`.
- A GitHub account. Forking the repositories you work on is recommended.

## Setup

### 1. Create fine-grained personal access tokens

sbx keeps two GitHub credentials apart, and its proxy picks one by the host
a request goes to:

| sbx secret | Sent to | Used for |
| --- | --- | --- |
| `copilot` | `*.githubcopilot.com` | Copilot model requests |
| `github` | `github.com`, `api.github.com` | git, `gh`, the GitHub MCP server |

The agent never sees either token. Using two tokens is necessary when the
repositories belong to an organization (e.g. `equinor`): the Copilot Requests
permission is an account permission, which GitHub only offers on tokens
owned by your user account, while a token for organization repositories must
be owned by the organization.

On GitHub: **Settings → Developer settings → Personal access tokens →
Fine-grained tokens → Generate new token**.

**Copilot token**

- **Resource owner:** your user account.
- **Repository access:** *Public repositories* (read-only).
- **Account permissions:** Copilot Requests: Read-only. It grants Copilot
  usage only, not repository access.

**Repository token**

- **Resource owner:** the owner of the repositories: your user account for
  a fork (e.g. `<you>/ert`), or the organization (e.g. `equinor`) to work
  on its repositories directly. Organizations may require an admin to
  approve the token; it stays pending until then.
- **Repository access:** *Only select repositories*.
- **Repository permissions:**
  - Contents: Read and write
  - Pull requests: Read and write
  - Actions: Read-only (lets the agent read CI logs)
  - Workflows: Read and write, only if the agent should edit `.github/workflows`
  - Issues: Read and write, optional

The agent can push and open PRs only in the selected repositories. Other
public repositories (e.g. upstream `equinor/ert` when you scope the token to
your fork) are read-only to it; you open PRs there yourself. Private
repositories you did not select, including a private upstream, are not
accessible at all; add them to the token if the agent needs to read them.

### 2. Store the tokens in sbx

```sh
sbx secret ls                    # check for existing secrets
sbx secret rm github -f          # remove an old global one, if present
sbx secret set copilot           # paste the Copilot token when prompted
sbx secret set github            # paste the repository token when prompted
```

These secrets are global, so every sandbox gets them. To give one sandbox
other tokens, e.g. one per organization, add `--sandbox <name>`; a
sandbox-scoped secret overrides the global one and takes effect in a running
sandbox without a restart. Remove leftovers with
`sbx secret rm <service> --sandbox <name> -f`.

Paste tokens at the prompt rather than passing `--token`, which records them
in your shell history.

Custom secrets for `*.githubcopilot.com` from an earlier setup (e.g. one
reusing `gh auth token` for `api.business.githubcopilot.com`) are no longer
needed once the `copilot` secret is set; remove them with
`sbx secret rm`.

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
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.2&dir=github-https" \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.2&dir=uv" \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.2&dir=pre-commit" \
  --kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v0.0.2&dir=ert"
```

The `ert` kit is only needed for ert (or other PyQt6 projects).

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
gh repo view <owner>/<repo>                   # repository token works
git remote -v                                 # https:// URLs
git push --dry-run origin HEAD:sbx-test       # succeeds for your fork
uv --version
uv sync --all-groups && uv run pytest -x ...
echo "$QT_QPA_PLATFORM"                       # offscreen (ert kit)
uv run pytest tests/ert/ui_tests/gui/test_export_dialog.py  # Qt works
git config core.hooksPath                     # /usr/local/share/sbx-pre-commit/hooks
pre-commit run --files <files>
```

## Network access

Together the kits allow five hosts, on port 443 only:

| Host | Kit | Used for |
| --- | --- | --- |
| `github.com` | `github-https`, `pre-commit` | git, hook repositories |
| `api.github.com` | `github-https` | `gh` |
| `pypi.org`, `files.pythonhosted.org` | `uv` | packages |
| `releases.astral.sh` | `uv` | managed Python builds |

The `ert` kit allows nothing. The agent workload adds its own hosts; check a
sandbox's effective rules with `sbx policy ls <name>`, and what it actually
contacted or was refused with `sbx policy log <name>`.

## Design choices

- **Hooks run on commit only.** The `pre-commit` kit installs a commit hook
  and nothing for other stages, so `git push` runs no hooks. Pre-push hooks
  tend to be slow test suites (ert's runs its rapid tests), and a push from
  the sandbox should not wait for, or be blocked by, them. Ask the agent to
  run tests when you want them, and let CI gate the rest.
- **ert's `actionlint` hook is skipped** (`SKIP=actionlint`, set by the `ert`
  kit). pre-commit would download a Go toolchain and build it, which needs
  access to the Go download hosts and several minutes. It only checks `.github/workflows`,
  and CI still runs it.
- **Qt libraries are part of the `ert` kit's image layer** rather than
  installed with apt when the sandbox is created. Only the libraries Qt
  links against are included, without the graphics drivers apt would pull
  in, and creation needs no package mirror. The files are not registered
  with dpkg, and they must come from the same Debian release as the sandbox
  base.

## Options

The `uv` kit takes an argument:

```sh
--kit-arg uv.version=0.13.12                       # uv release (default 0.13.12)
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
  none of the libraries Qt loads.
- **Repository hooks in `.git/hooks`** do not run inside the sandbox: the
  `pre-commit` kit sets `core.hooksPath` in the sandbox's git config, so git
  uses the kit's commit hook instead. A commit hook installed by
  `pre-commit install` on the host is replaced by an equivalent; others,
  such as pre-push or Git LFS hooks, are skipped. A repository that sets
  `core.hooksPath` itself keeps its own hooks, and the kit's hook does not
  run there.
- **First commit after creating a sandbox** installs the hook environments
  first (under 20 seconds for ert).
- **ert storage server behind the proxy:** sbx sends HTTP(S) through a proxy
  and only exempts `localhost`. ert's client reaches its local storage server
  by the sandbox's hostname and IP, so without the `ert` kit those requests hit
  the proxy and fail ("None of the URLs provided for the ert storage server
  worked"). The kit adds just those addresses to `NO_PROXY` for bash commands.
  This opens no outside access: sbx blocks direct connections that the network
  policy does not allow.
