# ert kit

Setup specific to [equinor/ert](https://github.com/equinor/ert) in a Docker
Sandbox. See the [main README](../README.md) for setup. This kit needs the
[`qt`](../qt/README.md) kit, which makes ert's GUI and its pytest setup
load, and the `uv` kit, which installs ert and runs its tests.

It:

- adds the sandbox's own hostname and IP to `NO_PROXY`, so ert can reach its
  local storage server;
- skips ert's `actionlint` pre-commit hook (`SKIP=actionlint`), which
  matters only with the `pre-commit` kit;
- tells the agent how to install ert and run its tests.

It allows no network hosts.

For ert, work on a fork (`<you>/ert`): scope the repository token to the
fork, let the agent push branches there, and open the PRs to `equinor/ert`
yourself.

## Verify

Inside the sandbox:

```sh
echo "$NO_PROXY"                              # lists the sandbox's hostname and IP
uv sync --all-groups
uv run pytest tests/ert/ui_tests/gui/test_export_dialog.py  # a GUI test passes
```

## Design choices

- **The storage server is exempted from the proxy.** sbx sends HTTP(S)
  through a proxy and only exempts `localhost`. ert's client reaches its
  local storage server by the sandbox's hostname and IP, so those requests
  would hit the proxy and fail ("None of the URLs provided for the ert
  storage server worked"). The kit adds just those addresses to `NO_PROXY`
  for bash commands. This opens no outside access: sbx blocks direct
  connections that the network policy does not allow.
- **The `actionlint` hook is skipped.** pre-commit would download a Go
  toolchain and build it, which needs access to the Go download hosts and
  several minutes. It only checks `.github/workflows`, and CI still runs it.

## Known limitations

- **Only processes started from a shell can reach the storage server.** The
  sandbox's IP is known only once it runs, and kits can set environment
  variables only when the sandbox is built, so the kit adds the addresses
  through the file every bash and login shell reads. Programs started
  without a shell, such as a test runner an editor connected to the sandbox
  starts directly, do not get them, and ert fails as described above. Start
  ert and its tests from a shell, or source `/etc/sandbox-persistent.sh`
  first.
