#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/../.."

uv run --with jsonschema --with pyyaml --with wcmatch \
    python scripts/customisations/validate-customisations.py "$@" 2>/dev/null

echo "customisations: ok"
