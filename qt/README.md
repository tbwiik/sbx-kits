# qt kit

Makes PyQt6 code and GUI tests run in a Docker Sandbox. See the
[main README](../README.md) for setup.

It:

- ships the system libraries PyQt6 links against, and a font, since the
  sandbox base image (Debian) has none of them;
- sets `QT_QPA_PLATFORM=offscreen`, since the sandbox has no display.

Without it, Qt cannot load. It allows no network hosts.

## Verify

Inside the sandbox:

```sh
echo "$QT_QPA_PLATFORM"                       # offscreen
uv run --no-project --with PyQt6 python -c \
  'from PyQt6.QtWidgets import QApplication; print(QApplication([]).platformName())'
```

## Design choices

- **Qt libraries are part of the kit's image layer** rather than installed
  with apt when the sandbox is created. Only the libraries Qt links against
  are included, without the graphics drivers apt would pull in, and creation
  needs no package mirror. The files are not registered with dpkg, and they
  must come from the same Debian release as the sandbox base.
- **Creating a sandbox fails if the Debian releases differ.** The kit's
  libraries replace the base's copies, so on another release they could
  break programs other than Qt. The kit records the release its libraries
  come from, and checks it against the base once, when the sandbox is
  created.
