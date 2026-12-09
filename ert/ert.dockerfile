# syntax=docker/dockerfile:1
FROM scratch
# Read by pre-commit. ert's actionlint hook would download and build a Go
# toolchain, which needs several more hosts and minutes. CI still runs it.
ENV SKIP=actionlint
