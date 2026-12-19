#!/usr/bin/env bash
# Headless project checks shared by local development and GitHub Actions.
# Run from anywhere: bash ci/run_smoke.sh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

timeout 45 godot --headless --path . --script res://tests/phase0_smoke.gd

log_file="$(mktemp)"
slice_smoke_log="$(mktemp)"
slice_log="$(mktemp)"
cleanup() {
  rm -f "$log_file" "$slice_smoke_log" "$slice_log"
}
trap cleanup EXIT

status=0
timeout 45 godot --headless --path . res://scenes/dev/bootstrap.tscn --quit-after 3 >"$log_file" 2>&1 || status=$?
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

smoke_status=0
timeout 45 godot --headless --path . --script res://tests/tactical_slice_smoke.gd >"$slice_smoke_log" 2>&1 || smoke_status=$?
cat "$slice_smoke_log"

if [[ "$smoke_status" -ne 0 ]]; then
  echo "error: tactical_slice_smoke exited with status $smoke_status" >&2
  exit "$smoke_status"
fi

if grep -Eq 'SCRIPT ERROR|Failed to load script|Parse Error|TACTICAL_SLICE_SMOKE_FAILED' "$slice_smoke_log"; then
  echo "error: tactical_slice_smoke reported errors" >&2
  exit 1
fi

if ! grep -Fq 'TACTICAL_SLICE_SMOKE_OK' "$slice_smoke_log"; then
  echo "error: tactical_slice_smoke did not report TACTICAL_SLICE_SMOKE_OK" >&2
  exit 1
fi

slice_status=0
timeout 45 godot --headless --path . res://scenes/world/tactical_slice.tscn --quit-after 45 >"$slice_log" 2>&1 || slice_status=$?
cat "$slice_log"

if [[ "$slice_status" -ne 0 ]]; then
  echo "error: tactical_slice scene exited with status $slice_status" >&2
  exit "$slice_status"
fi

if grep -Eq 'SCRIPT ERROR|Failed to load script|Parse Error' "$slice_log"; then
  echo "error: tactical_slice scene reported errors" >&2
  exit 1
fi

if ! grep -Fq '[TACTICAL VS] READY' "$slice_log"; then
  echo "error: tactical_slice scene did not report [TACTICAL VS] READY" >&2
  exit 1
fi
