# syntax=docker/dockerfile:1
FROM scratch
ARG PRE_COMMIT_VERSION
COPY --chmod=0755 <<EOF /usr/local/bin/pre-commit
#!/bin/sh
# pre-commit for the sandbox, at the release chosen when the kit was built.
exec uvx "pre-commit@${PRE_COMMIT_VERSION}" "\$@"
EOF
COPY --chmod=0755 files/hook /usr/local/share/sbx-pre-commit/hooks/pre-commit
