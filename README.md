# sbx-kits

Mixin kits for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`)
that make coding agents (tested with GitHub Copilot CLI) work well on Python
projects hosted on GitHub, such as [equinor/ert](https://github.com/equinor/ert).

| Kit | What it does |
| --- | --- |
| [`github-https`](github-https/github-https.yaml) | Rewrites SSH GitHub remotes (`git@github.com:…`, `ssh://git@github.com/…`) to HTTPS inside the sandbox, allows `github.com` and `api.github.com`, passes through your git identity, and tells the agent to report GitHub errors as they are. Your host keeps using SSH. |
| [`github-mcp`](github-mcp/github-mcp.yaml) | Replaces GitHub Copilot CLI's built-in GitHub MCP server with one running in the sandbox, so it has the same repository access as `gh`. Needs the `copilot-instructions` kit. |
| [`copilot-instructions`](copilot-instructions/copilot-instructions.yaml) | Makes the other kits' agent guidance reach GitHub Copilot CLI, by naming the file it reads instructions from. Without it, Copilot CLI does not see that guidance. |
| [`uv`](uv/uv.yaml) | Installs `uv`/`uvx`, allows PyPI and the host uv downloads Python from, and keeps the project virtualenv out of the workspace (`UV_PROJECT_ENVIRONMENT=/home/agent/.venv`), so your host `.venv` is untouched. |
| [`pre-commit`](pre-commit/README.md) | Runs the repository's pre-commit hooks on `git commit` in every repository in the sandbox, without writing to the workspace's `.git/hooks`, and puts `pre-commit` on PATH. Needs the `uv` kit. |
| [`qt`](qt/README.md) | Ships the system libraries PyQt6 needs and runs Qt offscreen, so Qt code and GUI tests run in the sandbox. |
| [`ert`](ert/README.md) | ert-specific setup: lets ert reach its local storage server past the proxy, skips its `actionlint` pre-commit hook, and tells the agent how to install and test ert. Needs the `qt` and `uv` kits. |

SSH is blocked in sandboxes, which is why the `github-https` kit exists. If your
remotes already use HTTPS, the rewrite does nothing.

Each release is also published as images in two sets, so you can add many kits
with a single `--kit`:

| Set | Kits |
| --- | --- |
| [`ert-copilot`](sets/ert-copilot.yaml) | All of the above, for working on ert with Copilot CLI. |
| [`python`](sets/python.yaml) | `github-https`, `uv` and `pre-commit`, for Python projects with any agent. |

## TL;DR

1. Create two fine-grained GitHub tokens
   ([details](#1-create-fine-grained-personal-access-tokens)): one owned by
   your account with only the Copilot Requests permission, and one for the
   repositories the agent works on, with Contents and Pull requests
   read/write.
2. Store them, allow this repository's images as a kit source, and start the
   sandbox from your ert checkout:

```sh
sbx secret set copilot           # paste the Copilot token
sbx secret set github            # paste the repository token
sbx settings set kit.allowedSources '["docker.io/","dhi.io/","ghcr.io/tbwiik/sbx-kits/"]'

cd path/to/ert
sbx run copilot --kit ghcr.io/tbwiik/sbx-kits/sets/ert-copilot:1.1.0
```

The sections below explain each step.

## Requirements

- `sbx` 0.51 or newer (tested with 0.55), logged in with `sbx login`.
- A GitHub account.

## Setup

### 1. Create fine-grained personal access tokens

sbx keeps two GitHub credentials apart, and its proxy picks one by the host
a request goes to:

| sbx secret | Sent to | Used for |
| --- | --- | --- |
| `copilot` | `*.githubcopilot.com` | Copilot model requests, Copilot CLI's built-in GitHub MCP server |
| `github` | `github.com`, `api.github.com` | git, `gh`, the `github-mcp` kit's MCP server |

The agent never sees either token. Using two tokens is necessary when the
repositories belong to an organization (e.g. `equinor`): the Copilot Requests
permission is an account permission, which GitHub only offers on tokens
owned by your user account, while a token for organization repositories must
be owned by the organization. Copilot CLI's built-in GitHub MCP server is
hosted on a `githubcopilot.com` host and so gets the Copilot token, which
reaches public repositories only; the `github-mcp` kit replaces it with a
server that uses the repository token.

On GitHub: **Settings → Developer settings → Personal access tokens →
Fine-grained tokens → Generate new token**.

**Copilot token**

- **Resource owner:** your user account.
- **Repository access:** *Public repositories* (read-only).
- **Account permissions:** Copilot Requests: Read-only. It grants Copilot
  usage only, not repository access.

**Repository token**

- **Resource owner:** the owner of the repositories: your user account for
  your own repositories and forks, or the organization (e.g. `equinor`) to
  work on its repositories. Organizations may require an admin to approve
  the token; it stays pending until then.
- **Repository access:** *Only select repositories*.
- **Repository permissions:**
  - Contents: Read and write
  - Pull requests: Read and write
  - Actions: Read-only (lets the agent read CI logs)
  - Workflows: Read and write, only if the agent should edit `.github/workflows`
  - Issues: Read and write, optional

The agent can push and open PRs only in the selected repositories. Other
public repositories are read-only to it. Private repositories you did not
select are not accessible at all; add them to the token if the agent needs
to read them.

### 2. Store the tokens in sbx

Store them with the `sbx secret set` commands from the [TL;DR](#tldr). Paste
the tokens at the prompt rather than passing `--token`, which records them
in your shell history. `sbx secret ls` shows what is already stored.

These secrets are global, so every sandbox gets them. To give one sandbox
other tokens, e.g. one per organization, add `--sandbox <name>`; a
sandbox-scoped secret overrides the global one. A scoped secret reaches only
that sandbox, so other sandboxes (including the smoke test's) still need the
global ones. Secrets can be set, changed or removed at any time, also after
the sandbox is created, and take effect in a running sandbox without a
restart. Remove a scoped one with
`sbx secret rm <service> --sandbox <name> -f`.

### 3. Allow this repository as a kit source

By default sbx only loads remote kits from `docker.io/` and `dhi.io/`. The
`sbx settings set kit.allowedSources` command from the [TL;DR](#tldr) adds
this repository's images on GitHub Container Registry. It replaces the list,
so include the entries you already have (`sbx settings get
kit.allowedSources`). To use kits straight from Git (see below), also add
`github.com/tbwiik/sbx-kits`.

Alternatively, clone the repository and pass local paths instead, e.g.
`--kit ../sbx-kits/uv`. Local paths must start with `./` or `../`.

### 4. Create the sandbox

Run the `sbx run` command from the [TL;DR](#tldr) in your project checkout.

- Pick the set that fits: `ert-copilot` for ert with Copilot CLI, `python`
  for other Python projects or other agents (e.g. `claude`). Add kits a set
  lacks with more `--kit` flags, e.g. the `copilot-instructions` and
  `github-mcp` kits to the `python` set for Copilot CLI.
- `latest` instead of a version (e.g. `sets/python:latest`) follows the
  newest release.
- Each kit is also published on its own, as
  `ghcr.io/tbwiik/sbx-kits/<kit>:<version>`. `ert` is only for ert, `qt`
  only for PyQt6 projects, and `copilot-instructions` and `github-mcp` only
  for Copilot CLI.
- A kit can also be built from this repository's source, e.g.
  `--kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v1.1.0&dir=uv"`,
  which needs `github.com/tbwiik/sbx-kits` in `kit.allowedSources`.
- `github-https` also passes through your git `user.name` and `user.email`;
  without it, configure them in the sandbox.
- Add `--name <name>` to choose the sandbox name.
- Add `--clone` to give the agent a private clone instead of a read-write mount
  of your checkout.

Kits are applied when a sandbox is created. To use them with an existing
sandbox, recreate it (`sbx rm <name>`). `sbx kit add <name> <kit>` applies
the git and network setup but not the agent instructions.

### 5. Verify

Inside the sandbox:

```sh
gh api user --jq .login                       # your login
gh repo view <owner>/<repo>                   # repository token works
git remote -v                                 # https:// URLs
git push --dry-run origin HEAD:sbx-test       # succeeds for a repository the token can write to
jq '.mcpServers | keys' ~/.copilot/mcp-config.json  # lists github-mcp-server
uv --version
uv sync --all-groups && uv run pytest -x ...
git config core.hooksPath                     # /usr/local/share/sbx-pre-commit/hooks
pre-commit run --files <files>
```

For Qt, see the [`qt` kit's README](qt/README.md#verify). To check every
kit at once, run [`tests/verify.sh`](tests/verify.sh) inside the sandbox.

## Network access

Together the kits allow five hosts, on port 443 only:

| Host | Kit | Used for |
| --- | --- | --- |
| `github.com` | `github-https`, `pre-commit` | git, hook repositories |
| `api.github.com` | `github-https`, `github-mcp` | `gh`, the GitHub MCP server |
| `pypi.org`, `files.pythonhosted.org` | `uv` | packages |
| `releases.astral.sh` | `uv` | managed Python builds |

The other kits allow nothing. The agent workload adds its own hosts; check a
sandbox's effective rules with `sbx policy ls <name>`, and what it actually
contacted or was refused with `sbx policy log <name>`.

## Options

The `uv` kit installs a pinned uv release. Choose another with
`--kit-arg uv.version=<release>`. Likewise, choose the `github-mcp` kit's
github-mcp-server release with `--kit-arg github-mcp.version=<release>`, and
the `pre-commit` kit's pre-commit release with
`--kit-arg pre-commit.version=<release>`. These versions are installed when
the kit is built, so they can only be chosen for kits built from Git or a
local path. Published images and sets come with the defaults.

## Known limitations

- **Linux arm64 wheels:** on Apple Silicon the sandbox is linux/aarch64. A
  locked dependency without a wheel for that platform makes
  `uv sync --locked` fail.
- **Copilot "Connected Connectors could not be loaded":** a harmless startup
  warning. Copilot's connector service rejects the Copilot token, which has
  only the Copilot Requests permission. MCP servers, including the GitHub MCP
  server, still work.
- **Copilot "MCP servers: 1 still pending (github-mcp-server)":** a harmless
  startup warning, shown while Copilot CLI is still connecting to the
  `github-mcp` kit's server. `/mcp` shows it as connected shortly after.

The `pre-commit` and `ert` kits' limitations are in their READMEs
([pre-commit](pre-commit/README.md#known-limitations),
[ert](ert/README.md#known-limitations)).

## Contributing

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/),
e.g. `docs: ...`, `feat(uv): ...`, `fix(ert): ...`.

Check a kit with `sbx kit validate ./<kit>`, and try it by passing its local
path to `--kit`. CI builds every kit for amd64 and arm64, which also
validates its descriptor, and lints the scripts and workflows.

Pinned versions (kit argument defaults, images, actions) are kept current by
[Renovate](https://docs.renovatebot.com/), once its GitHub app is installed
on the repository. A version that sets a kit argument's default is found
through a `# renovate:` comment above it.

Before a release, run the smoke test on the host. It creates a throwaway
sandbox from the kits in this checkout, checks inside it that each kit
works, and removes it again. It needs the `copilot` and `github` secrets.
Pass an ert checkout to also run one of ert's GUI tests:

```sh
tests/smoke-test.sh [path/to/ert]
```

To check an existing sandbox, run `tests/verify.sh [<kit>...]` inside it.

To release:

1. Set the version, without the `v`, in each set under [`sets/`](sets/):
   its `version:` and the tag of every `ref:`. A set can only list published
   images, so its refs name the images the release itself publishes.
2. Point the refs in the [TL;DR](#tldr) and [Create the
   sandbox](#4-create-the-sandbox) at the new version.
3. Commit, tag that commit with the version (e.g. `v1.2.0`), and push the
   tag.

The [release workflow](.github/workflows/release.yaml) then publishes every
kit to `ghcr.io/<owner>/sbx-kits/<kit>` and every set to
`ghcr.io/<owner>/sbx-kits/sets/<set>`, for amd64 and arm64, tagged with the
version and `latest`. A pre-release tag (e.g. `v1.2.0-rc.1`) does not move
`latest`. The workflow stops before publishing anything if a set names
another version or registry. When the repository moves to another owner,
change the owner in the sets' refs and the documented image references.

New packages on GitHub Container Registry are private. After the first
release, make each package public under the owner's **Packages → <package>
→ Package settings → Change visibility**.
