# sbx-kits

Mixin kits for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`)
that make coding agents (tested with GitHub Copilot CLI) work well on Python
projects hosted on GitHub, such as [equinor/ert](https://github.com/equinor/ert).

| Kit | What it does |
| --- | --- |
| [`github-https`](github-https/github-https.yaml) | Rewrites SSH GitHub remotes (`git@github.com:…`, `ssh://git@github.com/…`) to HTTPS inside the sandbox, allows `github.com` and `api.github.com`, passes through your git `user.name` and `user.email` (without this kit, set them in the sandbox), and tells the agent to report GitHub errors as they are. Your host keeps using SSH. |
| [`github-mcp`](github-mcp/github-mcp.yaml) | Replaces GitHub Copilot CLI's built-in GitHub MCP server with one running in the sandbox, so it has the same repository access as `gh`. Only makes a difference with [fine-grained tokens](docs/credentials.md); harmless otherwise. Needs the `copilot-instructions` kit. |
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

Log in with the GitHub CLI on the host, let sbx use its token, allow this
repository's images as a kit source, and start the sandbox from your ert
checkout:

```sh
gh auth login                                 # if `gh auth status` says you are not logged in
gh auth refresh -h github.com -s workflow     # optional: lets the agent push workflow changes
sbx secret set github --command 'gh auth token'
sbx settings set kit.allowedSources '["docker.io/","dhi.io/","ghcr.io/tbwiik/sbx-kits/"]'

cd path/to/ert
sbx run copilot --kit ghcr.io/tbwiik/sbx-kits/sets/ert-copilot:1.1.1
```

The sections below explain each step.

## Requirements

- `sbx` 0.51 or newer (tested with 0.57), logged in with `sbx login`.
- A GitHub account with a Copilot licence.
- The [GitHub CLI](https://cli.github.com/) (`gh`) on the host.

## Setup

### 1. Give sbx your GitHub credential

```sh
sbx secret set github --command 'gh auth token'
```

This stores the command, not the token: sbx runs `gh auth token` on the host
when it needs the token (and again every 55 minutes), and its proxy adds the
token to requests to GitHub and Copilot. The agent never sees the token.
The one `github` secret covers Copilot model requests, git, `gh` and both
GitHub MCP servers.

If you are not logged in with `gh` yet, run `gh auth login` and choose
*GitHub.com* and *Login with a web browser*. For organizations that use
SAML single sign-on, the browser login also authorizes
the token for the organization.

**What the agent can do with it.** The token is an OAuth token for the
GitHub CLI app. It acts as you, within its scopes. `gh auth login` grants
`repo`, `read:org` and `gist` by default; `gh auth status` shows the scopes
you have. With those, the agent has the same access as you to every
repository you can reach, public, private and in organizations: it can
read, push, open and merge pull requests, and comment on issues, wherever
you can. Branch protection and rulesets still apply. It is not full account
access:

| You can, the token cannot | Scope to add, if needed |
| --- | --- |
| Push commits that change `.github/workflows` | `workflow` |
| Change organization settings or teams | `admin:org` |
| Delete repositories | `delete_repo` |
| Publish packages | `write:packages` |
| Change your password, two-factor settings or tokens | (not possible) |

Add a scope with `gh auth refresh -h github.com -s <scope>`; the sbx secret
picks it up the next time it runs `gh auth token`. Organizations can block
OAuth apps; if `gh` cannot see an organization's repositories, an
organization owner has to approve the GitHub CLI app.

Because the agent can write to every repository you can, use this setup on
your own machine for your own work. The sandbox mostly limits what the agent
does locally: which files it can change and which hosts it can reach. What
it does remotely, on GitHub, is limited only by the token. To limit the
agent to selected repositories, use [fine-grained tokens](docs/credentials.md)
instead.

The secret is global, so every sandbox gets it, and changes take effect in
running sandboxes without a restart. `sbx secret ls` shows what is stored.
Do not also store a `copilot` secret: sbx would send that one to Copilot
instead (remove it with `sbx secret rm copilot -f`).

### 2. Allow this repository as a kit source

By default sbx only loads remote kits from `docker.io/` and `dhi.io/`. The
`sbx settings set kit.allowedSources` command from the [TL;DR](#tldr) adds
this repository's images on GitHub Container Registry. It replaces the list,
so include the entries you already have (`sbx settings get
kit.allowedSources`). To use kits straight from Git (see below), also add
`github.com/tbwiik/sbx-kits`.

Alternatively, clone the repository and pass local paths instead, e.g.
`--kit ../sbx-kits/uv`. Local paths must start with `./` or `../`.

### 3. Create the sandbox

Run the `sbx run` command from the [TL;DR](#tldr) in your project checkout.
`copilot` names the agent; use e.g. `claude` for another.

Choosing kits:

- Pick the set that fits: `ert-copilot` for ert with Copilot CLI, `python`
  for other Python projects or other agents. Add kits a set lacks with more
  `--kit` flags, e.g. the `copilot-instructions` and `github-mcp` kits to
  the `python` set for Copilot CLI.
- Each kit is also published on its own, as
  `ghcr.io/tbwiik/sbx-kits/<kit>:<version>`. `ert` is only for ert, `qt`
  only for PyQt6 projects, and `copilot-instructions` and `github-mcp` only
  for Copilot CLI.
- A kit can also be built from this repository's source, e.g.
  `--kit "git+https://github.com/tbwiik/sbx-kits.git#ref=v1.1.1&dir=uv"`,
  which needs `github.com/tbwiik/sbx-kits` in `kit.allowedSources`.

Other useful `sbx run` flags:

- `--name <name>` chooses the sandbox name.
- `--clone` gives the agent a private clone instead of a read-write mount of
  your checkout.

Kits are applied only when a sandbox is created. To change an existing
sandbox's kits, remove it with `sbx rm <name>` and run `sbx run` again.

### 4. Verify

Inside the sandbox, run the checks for the kits you added:

```sh
# github-https
gh api user --jq .login                       # your login
gh repo view <owner>/<repo>                   # the token reaches the repository
git remote -v                                 # https:// URLs
git push --dry-run origin HEAD:sbx-test       # succeeds for a repository the token can write to
git config user.email                         # your host git email

# github-mcp
jq '.mcpServers | keys' ~/.copilot/mcp-config.json  # lists github-mcp-server

# uv
uv --version
uv sync && uv run pytest                      # in a Python project

# pre-commit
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
- **Copilot "MCP servers: 1 still pending (github-mcp-server)":** a harmless
  startup warning, shown while Copilot CLI is still connecting to the
  `github-mcp` kit's server. `/mcp` shows it as connected shortly after.

The `pre-commit` and `ert` kits' limitations are in their READMEs
([pre-commit](pre-commit/README.md#known-limitations),
[ert](ert/README.md#known-limitations)), and those of the fine-grained
token setup in [docs/credentials.md](docs/credentials.md#known-limitations).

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
works, and removes it again. It needs the `github` secret.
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
   sandbox](#3-create-the-sandbox) at the new version.
3. Commit, tag that commit with the version (e.g. `v1.2.0`), and push the
   tag.

The [release workflow](.github/workflows/release.yaml) then publishes every
kit to `ghcr.io/<owner>/sbx-kits/<kit>` and every set to
`ghcr.io/<owner>/sbx-kits/sets/<set>`, for amd64 and arm64, tagged with the
version. The workflow stops before publishing anything if a set names
another version or registry. When the repository moves to another owner,
change the owner in the sets' refs and the documented image references.

The packages are linked to this repository and take on its visibility, so
they are public while the repository is.
