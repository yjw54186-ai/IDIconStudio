#!/bin/bash
set -euo pipefail
find . -name '*.b64' -not -path './CodaPkg/*' | while read -r f; do
  out="${f%.b64}"
  mkdir -p "$(dirname "$out")"
  base64 -D -i "$f" -o "$out" 2>/dev/null || base64 -d "$f" > "$out"
  rm "$f"
done
echo "binary assets decoded"
