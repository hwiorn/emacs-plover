#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "=== Running Emacs-Plover ERT Suite + Coverage ==="
emacs -Q --batch \
  -L "$ROOT_DIR" \
  -L "$ROOT_DIR/test" \
  -l plover-coverage \
  -f plover-coverage-run
