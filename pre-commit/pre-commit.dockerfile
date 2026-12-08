# syntax=docker/dockerfile:1
FROM scratch
COPY --chmod=0755 files/bin/pre-commit files/bin/ruff /usr/local/bin/
COPY --chmod=0755 files/hooks/hook /usr/local/share/sbx-pre-commit/hooks/pre-commit
COPY --chmod=0755 files/hooks/hook /usr/local/share/sbx-pre-commit/hooks/pre-push
