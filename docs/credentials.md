# Fine-grained token setup

The [main README](../README.md#1-give-sbx-your-github-credential) gives sbx
your GitHub CLI token, which lets the agent do in any repository what you
can. This page sets up two fine-grained personal access tokens instead, so
that the agent can write only to the repositories you select.

The sandbox mostly limits what the agent does locally: which files it can
change and which hosts it can reach. Once GitHub is reachable, what the
agent does there is limited only by the token, so scoping the token is what
limits its remote actions.

## How sbx picks a token

sbx keeps two GitHub credentials apart, and its proxy picks one by the host
a request goes to:

| sbx secret | Sent to | Used for |
| --- | --- | --- |
| `copilot` | `*.githubcopilot.com` | Copilot model requests, Copilot CLI's built-in GitHub MCP server |
| `github` | `github.com`, `api.github.com` | git, `gh`, the `github-mcp` kit's MCP server |

Without a `copilot` secret, sbx sends the `github` secret to both, which is
what the main README's setup relies on.

The agent never sees either token. Two tokens keep Copilot usage and
repository access apart, and are necessary when the repositories belong to
an organization: the Copilot Requests permission is an account permission,
which GitHub only offers on tokens owned by your user account, while a
token for organization repositories must be owned by the organization.
Copilot CLI's built-in GitHub MCP server is hosted on a `githubcopilot.com`
host and so gets the Copilot token, which reaches public repositories only;
the `github-mcp` kit replaces it with a server that uses the repository
token.

## 1. Create the tokens

On GitHub: **Settings → Developer settings → Personal access tokens →
Fine-grained tokens → Generate new token**.

**Copilot token**

- **Resource owner:** your user account.
- **Repository access:** *Public repositories* (read-only).
- **Account permissions:** Copilot Requests: Read-only. It grants Copilot
  usage only, not repository access.

**Repository token**

- **Resource owner:** the owner of the repositories: your user account for
  your own repositories and forks, or the organization to work on its
  repositories directly. Organizations may require an admin to approve the
  token; it stays pending until then.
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

## 2. Store the tokens in sbx

If you followed the main README, first remove the `gh auth token` secret:

```sh
sbx secret rm github -f
```

Then store the tokens, pasting each at the prompt rather than passing
`--token`, which records it in your shell history:

```sh
sbx secret set copilot           # paste the Copilot token
sbx secret set github            # paste the repository token
```

`sbx secret ls` shows what is stored.

These secrets are global, so every sandbox gets them. To give one sandbox
other tokens, e.g. one per organization, add `--sandbox <name>`; a
sandbox-scoped secret overrides the global one. A scoped secret reaches only
that sandbox, so other sandboxes (including the smoke test's) still need the
global ones. Secrets can be set, changed or removed at any time, also after
the sandbox is created, and take effect in a running sandbox without a
restart. Remove a scoped one with
`sbx secret rm <service> --sandbox <name> -f`.

## 3. Add the `github-mcp` kit

With these tokens, Copilot CLI's built-in GitHub MCP server reaches public
repositories only. The `github-mcp` kit (part of the `ert-copilot` set)
gives the agent an MCP server with the repository token's access. Then
continue with [creating the sandbox](../README.md#3-create-the-sandbox).

## Known limitations

- **Copilot "Connected Connectors could not be loaded":** a harmless startup
  warning. Copilot's connector service rejects the Copilot token, which has
  only the Copilot Requests permission. MCP servers, including the GitHub MCP
  server, still work.
