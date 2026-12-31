#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
unset T3CODE_THREAD_ID T3CODE_HOME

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
reject '{"agent":"Example","title":"Test","fields":[{"type":"image","id":"a","label":"A"}]}' 'Supply path for image fields only'
reject '{"agent":"Example","title":"Test","fields":[{"type":"label","id":"a","label":"A","path":"/tmp/a.png"}]}' 'Supply path for image fields only'
reject '{"agent":"Example","title":"Test","fields":[{"type":"image","id":"a","label":"A","path":"a.png"}]}' 'local image'
reject '{"agent":"Example","title":"Test","fields":[{"type":"image","id":"a","label":"A","path":"/etc/hosts"}]}' 'local image'
reject '{"agent":"Example","title":"Test","fields":[{"type":"image","id":"a","label":"A","path":"/tmp/a.png","required":true}]}' 'Cannot require'
reject '{"agent":"Example","title":"Test","fields":[{"type":"buttons","id":"a","label":"A","options":["A"]},{"type":"checkbox","id":"b","label":"B"}]}' 'only input'
reject '{"agent":"Example","title":"Test","thread":true,"fields":[{"type":"label","id":"a","label":"A"}]}' 'Set thread to false'
reject '{"agent":"Example","title":"Test","thread":{"environment":"e","id":" "},"fields":[{"type":"label","id":"a","label":"A"}]}' 'Set thread to false'
reject '{"agent":"Example","title":"Test","thread":{"environment":"e","id":"t","url":"u"},"fields":[{"type":"label","id":"a","label":"A"}]}' 'Unknown thread key'
reject '{"agent":"Example","title":"Test","fields":[{"type":"buttons","id":"a","label":"A","options":["A","B"],"closes":[false]}]}' 'one boolean per option'
reject '{"agent":"Example","title":"Test","fields":[{"type":"radio","id":"a","label":"A","options":["A"],"closes":[false]}]}' 'Only buttons accept closes'

# The thread button opens the calling thread unless the request says otherwise.
home=$(mktemp -d)
trap 'rm -rf -- "$home"' EXIT
export T3CODE_HOME="$home" T3CODE_THREAD_ID='thread:1/a%3A'
notice='{"agent":"Example","title":"Test","fields":[{"type":"label","id":"a","label":"A"}]'
[[ $(check "$notice}") == '{"status":"valid"}' ]]
mkdir "$home/userdata"
echo env-1 > "$home/userdata/environment-id"
[[ $(check "$notice}") == '{"status":"valid","thread":"t3code://threads/env-1/thread%3A1%2Fa%253A"}' ]]
[[ $(check "$notice,\"thread\":false}") == '{"status":"valid"}' ]]
[[ $(check "$notice,\"thread\":{\"environment\":\"e2\",\"id\":\"t2\"}}") == '{"status":"valid","thread":"t3code://threads/e2/t2"}' ]]
echo "Request validation passed"
