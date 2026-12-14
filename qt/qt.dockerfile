# syntax=docker/dockerfile:1
#
# The libraries PyQt6's Qt links against that the sandbox base lacks, plus a
# font and its fontconfig setup. Only these packages' files are carried over,
# not their dependencies: the rest (Mesa drivers, LLVM, X11 data) is not
# needed by Qt's offscreen platform. The release must match the sandbox
# base's Debian release.
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS qt-libs
ARG PACKAGES="\
    libglib2.0-0t64 libdbus-1-3 libxkbcommon0 libatomic1 \
    libgl1 libglx0 libegl1 libglvnd0 \
    libx11-6 libxcb1 libxau6 libxdmcp6 \
    libfontconfig1 libfreetype6 libpng16-16t64 \
    fontconfig-config fonts-dejavu-core"
RUN apt-get update \
    && apt-get install -y --no-install-recommends $PACKAGES \
    && mkdir /out \
    && dpkg -L $PACKAGES | grep -v -E '^/usr/share/(doc|man|lintian|bug)/' \
        | while read -r path; do \
            if [ -L "$path" ] || [ -f "$path" ]; then echo "$path"; fi; \
        done | sort -u | xargs cp -a --parents -t /out \
    && cp -a --parents /etc/fonts /out \
    && mkdir -p /out/usr/local/share/sbx-qt \
    && cp /etc/os-release /out/usr/local/share/sbx-qt/os-release

FROM scratch
COPY --from=qt-libs /out/ /
COPY --chmod=0755 files/check-debian-release /usr/local/bin/sbx-qt-check-debian-release
ENV QT_QPA_PLATFORM=offscreen
