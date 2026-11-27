#!/usr/bin/env bash
# Zero-IO mechanical check: core must build for both backends.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.moon/bin:$PATH"

moon check --target wasm-gc
moon build --target wasm-gc
moon build --target native
if ! native_output=$(moon test 2>&1); then
  printf '%s\n' "$native_output"
  exit 1
fi
printf '%s\n' "$native_output"
if ! wasm_output=$(moon test --target wasm-gc 2>&1); then
  printf '%s\n' "$wasm_output"
  exit 1
fi
printf '%s\n' "$wasm_output"
native_count=$(printf '%s\n' "$native_output" | grep '^Total tests:' | tail -n 1)
wasm_count=$(printf '%s\n' "$wasm_output" | grep '^Total tests:' | tail -n 1)
if [ -z "$native_count" ] || [ "$native_count" != "$wasm_count" ]; then
  echo "dual-target test count mismatch: native='$native_count' wasm-gc='$wasm_count'" >&2
  exit 1
fi
python3 scripts/audit-guard-selftest.py

paths=()
for p in src web facade.mbt; do
  [ -e "$p" ] && paths+=("$p")
done
if [ ${#paths[@]} -gt 0 ]; then
  if grep -RnE '@fs|@sys|println|extern "C"' "${paths[@]}"; then
    echo "zero-IO guard violated: IO found in core" >&2
    exit 1
  fi
fi
echo "ALL CHECKS PASS"