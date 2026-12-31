# Optional desktop checks

Run from the checkout on an unlocked Mac. Each command opens one form.

- `scripts/ask < examples/quick.json` — Press 2. Expect a submitted answer of `{"size":"Full size"}`.
- `scripts/ask < examples/details.json` — Type a name, Tab to Format, press Right, then Tab to Photos and press Space. Submit. Expect PDF and `["Photos","Dates"]`.
- `scripts/ask < examples/files.json` — Check that the first sheet selects one file and the second selects one folder. Reopen either and cancel the sheet. The original path should remain. Press Escape in the form. Expect exactly `{"status":"cancelled"}`.
- Run the command below. The heading and actions should stay visible. Click the required-field hint to reach the last input, enter a value and submit. Only the two inputs should appear in answers.

```sh
{
  printf '{"title":"Long form","agent":"Example","fields":[{"type":"text","id":"first","label":"First"},'
  for i in {1..60}; do
    printf '{"type":"label","id":"row%s","label":"Line %s"},' "$i" "$i"
  done
  printf '{"type":"text","id":"last","label":"Last","required":true}]}'
} | scripts/ask
```
