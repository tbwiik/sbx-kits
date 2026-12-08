# syntax=docker/dockerfile:1
#
# The libraries PyQt6's Qt links against that the sandbox base lacks, plus a
# font and its fontconfig setup. Only these packages' files are carried over,
# not their dependencies: the rest (Mesa drivers, LLVM, X11 data) is not
# needed by Qt's offscreen platform. The release must match the sandbox
# base's Debian release.
FROM debian:trixie-slim AS qt-libs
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
    && cp -a --parents /etc/fonts /out

FROM scratch
COPY --from=qt-libs /out/ /
ENV QT_QPA_PLATFORM=offscreen
# Read by pre-commit: ert's actionlint hook needs a Go toolchain.
ENV SKIP=actionlint
