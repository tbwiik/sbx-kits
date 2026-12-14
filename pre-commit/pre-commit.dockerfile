# syntax=docker/dockerfile:1
FROM scratch
ARG PRE_COMMIT_VERSION
COPY <<EOF /usr/local/share/sbx-pre-commit/version
${PRE_COMMIT_VERSION}
EOF
COPY --chmod=0755 files/pre-commit /usr/local/bin/pre-commit
COPY --chmod=0755 files/hook /usr/local/share/sbx-pre-commit/hooks/pre-commit
