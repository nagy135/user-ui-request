# Optional desktop checks

Run from the checkout on an unlocked Mac. Each command opens one form.

- `scripts/ask < examples/quick.json` — Press 2. Expect a submitted answer of `{"size":"Full size"}`.
- `scripts/ask < examples/details.json` — Type a name, Tab to Format, press Right, then Tab to Photos and press Space. Submit. Expect PDF and `["Photos","Dates"]`.
- `scripts/ask < examples/files.json` — Check that the first sheet selects one file and the second selects one folder. Reopen either and cancel the sheet. The original path should remain. Press Escape in the form. Expect exactly `{"status":"cancelled"}`.
- `scripts/ask < examples/notice.json` from a T3 Code agent — Press Return. T3 Code should come forward on the calling thread and the result should be `{"answers":{},"status":"submitted"}`. In any other example, Command-O should open the thread and leave the form in place.
- `scripts/ask < examples/actions.json` — Press 1 twice, then Command-O. The form should stay open with a check mark on the first button, and an `action` line should appear for each press. Press 2. Expect a submitted answer and the form should close.
- In any example, drag the handle at the top middle. The form should follow the pointer and stay where it is released.
- In `examples/details.json` and `examples/files.json`, move the pointer over every choice, button, dropdown, slider and required-field hint. Each should highlight and show the pointing hand. A disabled Submit should do neither.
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
