# pre-commit kit

Runs a repository's [pre-commit](https://pre-commit.com) hooks on
`git commit` in every repository in a Docker Sandbox, and puts `pre-commit`
on PATH. See the [main README](../README.md) for setup; this kit needs the
`uv` kit.

## Design choices

- **Hooks are enabled sandbox-wide, not per repository.** The kit sets git's
  `core.hooksPath` in the sandbox's own git config instead of running
  `pre-commit install`, which would write into the workspace's `.git/hooks`.
  That directory belongs to your host checkout, and hooks installed there
  would point at sandbox paths.
- **Hooks run on commit only.** The kit installs a commit hook and nothing
  for other stages, so `git push` runs no hooks. Pre-push hooks tend to be
  slow test suites (ert's runs its rapid tests), and a push from the sandbox
  should not wait for, or be blocked by, them. Ask the agent to run tests
  when you want them, and let CI gate the rest.

## Known limitations

- **Repository hooks in `.git/hooks`** do not run inside the sandbox, since
  git uses the kit's commit hook instead. A commit hook installed by
  `pre-commit install` on the host is replaced by an equivalent; others,
  such as commit-msg, pre-push or Git LFS hooks, are skipped. A repository
  that sets `core.hooksPath` itself keeps its own hooks, and the kit's hook
  does not run there.
- **First commit after creating a sandbox** installs the hook environments
  first (under 20 seconds for ert).
