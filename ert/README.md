# ert kit

Makes [equinor/ert](https://github.com/equinor/ert)'s test suite, including
its Qt/GUI tests, run in a Docker Sandbox. See the
[main README](../README.md) for setup; this kit goes alongside the
`github-https`, `uv` and `pre-commit` kits.

It:

- ships the system libraries PyQt6 links against, and a font, since the
  sandbox base image (Debian) has none of them;
- sets `QT_QPA_PLATFORM=offscreen`, since the sandbox has no display;
- adds the sandbox's own hostname and IP to `NO_PROXY`, so ert can reach its
  local storage server;
- skips ert's `actionlint` pre-commit hook (`SKIP=actionlint`);
- tells the agent how to install ert and run its tests.

Without it, ert's tests fail at startup because Qt cannot load. It is also
useful for other PyQt6 projects. It allows no network hosts.

## Verify

Inside the sandbox:

```sh
echo "$QT_QPA_PLATFORM"                       # offscreen
uv sync --all-groups
uv run pytest tests/ert/ui_tests/gui/test_export_dialog.py  # Qt works
```

## Design choices

- **The `actionlint` hook is skipped.** pre-commit would download a Go
  toolchain and build it, which needs access to the Go download hosts and
  several minutes. It only checks `.github/workflows`, and CI still runs it.
- **Qt libraries are part of the kit's image layer** rather than installed
  with apt when the sandbox is created. Only the libraries Qt links against
  are included, without the graphics drivers apt would pull in, and creation
  needs no package mirror. The files are not registered with dpkg, and they
  must come from the same Debian release as the sandbox base.

## Known limitations

- **Storage server behind the proxy:** sbx sends HTTP(S) through a proxy and
  only exempts `localhost`. ert's client reaches its local storage server by
  the sandbox's hostname and IP, so without this kit those requests hit the
  proxy and fail ("None of the URLs provided for the ert storage server
  worked"). The kit adds just those addresses to `NO_PROXY` for bash
  commands. This opens no outside access: sbx blocks direct connections that
  the network policy does not allow.
