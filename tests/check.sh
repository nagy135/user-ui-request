#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

check() {
  printf '%s\n' "$1" | scripts/ask --check
}

reject() {
  local error
  if error=$(check "$1" 2>&1) || [[ "$error" != *"$2"* ]]; then
    echo "Expected failure containing $2, got $error" >&2
    exit 1
  fi
}

for example in examples/*.json; do
  [[ $(scripts/ask --check < "$example") == '{"status":"valid"}' ]]
done
reject '{"agent":"Example","title":"Test","fields":[{"type":"text","id":"a","label":"A","reqired":true}]}' 'Unknown field key'
reject '{"agent":"Example","title":"Test","fields":[{"type":"file","id":"a","label":"A","default":"/tmp/path"}]}' 'Invalid default'
reject '{"agent":"Example","title":"Test","fields":[{"type":"folder","id":"a","label":"A","placeholder":"B"}]}' 'Unexpected placeholder'
reject '{"agent":"Example","title":"Test","fields":[{"type":"checkboxes","id":"a","label":"A","options":["A","B"],"default":["A","A"]}]}' 'Invalid default'
reject '{"agent":"Example","title":"Test","fields":[{"type":"dropdown","id":"a","label":"A","options":["A","A"]}]}' 'distinct'
reject '{"agent":"Example","title":"Test","fields":[]}' 'Supply a title'
reject '{"agent":"Example","title":"Test","fields":[{"type":"text","id":"a","label":"A"},{"type":"folder","id":"a","label":"B"}]}' 'unique'
reject '{"agent":"Example","title":"Test","fields":[{"type":"slider","id":"a","label":"A","step":0}]}' 'slider'
reject '{"agent":"Example","title":"Test","fields":[{"type":"radio","id":"a","label":"A","options":["A","B"],"default":"C"}]}' 'Invalid default'
reject '{"agent":"Example","title":"Test","fields":[{"type":"images","id":"a","label":"A","options":["A"],"images":["https://example.com/image.jpg"]}]}' 'local image'
reject '{"agent":"Example","title":"Test","fields":[{"type":"buttons","id":"a","label":"A","options":["A"]},{"type":"checkbox","id":"b","label":"B"}]}' 'only input'
echo "Request validation passed"
