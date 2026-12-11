#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "=== Running Emacs-Plover ERT Test Suite ==="
emacs -Q --batch \
  -L "$ROOT_DIR" \
  -L "$ROOT_DIR/test" \
  -l ert \
  -l plover-test \
  -f ert-run-tests-batch-and-exit
