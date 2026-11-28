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
native_tests=${native_count#Total tests: }
native_tests=${native_tests%%,*}
if [ "$native_tests" -lt 350 ]; then
  echo "dual-target test count below frozen minimum 350: $native_tests" >&2
  exit 1
fi
python3 scripts/check_test_inventory.py
python3 scripts/generate_support_matrix.py --check
if ! python3 scripts/audit-corpus.py --json _build/check-audit-corpus.json > /dev/null; then
  cat _build/check-audit-corpus.json
  exit 1
fi
if ! python3 scripts/audit-exclusions.py --json _build/check-audit-exclusions.json > /dev/null; then
  cat _build/check-audit-exclusions.json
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