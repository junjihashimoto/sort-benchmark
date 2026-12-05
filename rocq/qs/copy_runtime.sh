#!/usr/bin/env bash
# Copy Rocq's own kernel implementations of Uint63 and Parray (the modules that
# ExtrOCamlInt63 / ExtrOCamlPArray target) into rocq/qs/runtime/.
# These files belong to Rocq (LGPL-2.1) and are not part of this repository.
#
# The kernel directory is found from the `rocq` binary on PATH
# (<rocq>/lib/rocq-runtime/kernel); override with ROCQ_KERNEL_DIR.
#
# One change is applied to uint63.ml: its C stub `external to_float` is
# replaced by plain OCaml, so no C stubs need to be linked. The sort never
# calls to_float.
set -euo pipefail
D=$(cd "$(dirname "$0")" && pwd)
if [ -z "${ROCQ_KERNEL_DIR:-}" ]; then
  ROCQ_BIN=$(readlink -f "$(command -v rocq)")
  ROCQ_KERNEL_DIR=$(dirname "$ROCQ_BIN")/../lib/rocq-runtime/kernel
fi
K=$ROCQ_KERNEL_DIR
mkdir -p "$D/runtime"
for f in uint63.ml uint63.mli parray.ml parray.mli; do
  cp "$K/$f" "$D/runtime/$f"
  chmod u+w "$D/runtime/$f"
done

# Replace the 3-line `external to_float ... [@@noalloc]` declaration.
awk '
  /^external to_float/ { skip = 1 }
  skip && /\[@@noalloc\]/ {
    print "(* BENCH CHANGE: the C stub is replaced by plain OCaml (unused by the sort). *)"
    print "let to_float (i : int) : float = Int64.to_float (to_uint64 i)"
    skip = 0; next
  }
  !skip { print }
' "$D/runtime/uint63.ml" > "$D/runtime/uint63.ml.new"
mv "$D/runtime/uint63.ml.new" "$D/runtime/uint63.ml"
grep -q "BENCH CHANGE" "$D/runtime/uint63.ml" || { echo "to_float patch did not apply" >&2; exit 1; }
ls -l "$D/runtime"
