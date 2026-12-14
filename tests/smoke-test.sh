#!/bin/sh
# Creates a throwaway sandbox from this checkout's kits, runs the checks in
# verify.sh inside it, and removes the sandbox again. Run it on the host,
# where sbx is installed and the `copilot` and `github` secrets are stored.
#
# Usage: tests/smoke-test.sh [WORKSPACE]
#
# WORKSPACE defaults to an empty temporary directory. Pass an ert checkout
# to also run one of ert's GUI tests in it.
set -eu

name="sbx-kits-smoke-$$"
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=""

cleanup() {
  sbx rm --force "$name" >/dev/null 2>&1 || true
  [ -z "$tmp" ] || rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

if [ $# -gt 0 ]; then
  workspace=$(cd "$1" && pwd)
else
  tmp=$(mktemp -d)
  workspace=$(cd "$tmp" && pwd)
fi

# A kit is a directory holding a descriptor of the same name.
# sbx takes relative local kit paths only in the ./<kit> form.
cd "$repo"
kits=""
set --
for descriptor in */*.yaml; do
  kit=$(dirname "$descriptor")
  [ "$descriptor" = "$kit/$kit.yaml" ] || continue
  kits="$kits $kit"
  set -- "$@" --kit "./$kit"
done

sbx create --no-input --no-progress --name "$name" "$@" copilot "$workspace"

# The script is passed as an argument, not on stdin, so that commands it
# runs cannot read the rest of it. A login shell reads the same environment
# files as the agent's shell.
# shellcheck disable=SC2086 # $kits is a list of kit names.
sbx exec --no-progress -w "$workspace" "$name" \
  bash -l -c "$(cat tests/verify.sh)" verify.sh $kits
