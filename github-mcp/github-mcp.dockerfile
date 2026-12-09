# syntax=docker/dockerfile:1
ARG GITHUB_MCP_SERVER_VERSION
FROM ghcr.io/github/github-mcp-server:${GITHUB_MCP_SERVER_VERSION} AS server

FROM scratch
COPY --from=server /server/github-mcp-server /usr/local/libexec/github-mcp-server
COPY --chmod=0755 files/sbx-github-mcp-server /usr/local/bin/sbx-github-mcp-server
