# syntax=docker/dockerfile:1
FROM scratch
COPY --chmod=0755 files/configure-no-proxy /usr/local/bin/sbx-ert-configure-no-proxy
# --chmod also applies to the parent directories COPY creates, so a mode
# without execute bits would make /usr/local/share untraversable.
COPY --chmod=0755 files/no-proxy.sh /usr/local/share/sbx-ert/no-proxy.sh
# Read by pre-commit; the README explains why.
ENV SKIP=actionlint
