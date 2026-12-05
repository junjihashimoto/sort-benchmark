#!/usr/bin/env bash
# Print the toolchain versions (the format of results/versions.txt).
. "$(dirname "$0")/env.sh"
gcc --version | head -1
rustc --version
echo "ocamlopt $(ocamlopt -version) flambda=$(ocamlopt -config-var flambda)"
rocq --version | head -1
(cd "$ROOT/lean" && "$LAKE" env lean --version)
"$GNU_TIME" --version 2>&1 | head -1
