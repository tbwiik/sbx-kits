# syntax=docker/dockerfile:1
ARG UV_VERSION
FROM ghcr.io/astral-sh/uv:${UV_VERSION} AS uv

FROM scratch
COPY --from=uv /uv /uvx /usr/local/bin/
