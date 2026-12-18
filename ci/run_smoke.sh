#!/usr/bin/env bash
# Headless project checks shared by local development and GitHub Actions.
# Run from anywhere: bash ci/run_smoke.sh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

godot --headless --path . --script res://tests/phase0_smoke.gd

log_file="$(mktemp)"
cleanup() {
  rm -f "$log_file"
}
trap cleanup EXIT

status=0
godot --headless --path . --quit-after 3 >"$log_file" 2>&1 || status=$?
cat "$log_file"

if [[ "$status" -ne 0 ]]; then
  echo "error: bootstrap scene exited with status $status" >&2
  exit "$status"
fi

if grep -Eq 'SCRIPT ERROR|Failed to load script|PHASE 0 FAILED' "$log_file"; then
  echo "error: bootstrap scene reported errors" >&2
  exit 1
fi

if ! grep -Fq '[Phase 0] OK' "$log_file"; then
  echo "error: bootstrap scene did not report [Phase 0] OK" >&2
  exit 1
fi
