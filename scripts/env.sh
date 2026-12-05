# Sourced by the other scripts. Paths are relative to the repository root.
# Tools are taken from PATH (see README.md for the Nix commands we used).
#   LAKE      lake binary (default: lake, from elan; lean/lean-toolchain picks v4.36.0)
#   GNU_TIME  GNU time binary (default: the first `time` executable on PATH)
#   ROCQPATH  must point at the Rocq Stdlib, e.g. <stdlib>/lib/coq/9.1/user-contrib
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BIN=$ROOT/bin
mkdir -p "$BIN"
LAKE=${LAKE:-lake}
GNU_TIME=${GNU_TIME:-$(type -P time || true)}

need_rocqpath() {
  if [ -z "${ROCQPATH:-}" ]; then
    echo "ROCQPATH is not set; point it at <rocq-stdlib>/lib/coq/9.1/user-contrib (see README.md)" >&2
    exit 1
  fi
  export ROCQPATH
}

need_gnu_time() {
  if [ -z "$GNU_TIME" ] || ! "$GNU_TIME" --version 2>&1 | grep -q GNU; then
    echo "GNU time not found; install it or set GNU_TIME" >&2
    exit 1
  fi
}
