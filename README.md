# User UI Request

A macOS command that turns a JSON request into a floating, borderless SwiftUI form. It reads one request from standard input, waits for the person at the Mac, writes one JSON result to standard output and exits.

## Try it

Use a Mac with a local desktop session and Swift installed through Xcode or the Command Line Tools. The launcher compiles the helper on first use and caches it under `~/Library/Caches/user-ui-request`.

```sh
scripts/ask --check < examples/details.json
scripts/ask < examples/details.json
scripts/ask < examples/quick.json
```

The first command validates the request without opening a window. Run `tests/check.sh` for the validation tests.

## Request

Supply a title, an agent name and an array of fields. The optional project name defaults to the current directory name. Use `submit` to change the submit button label.

```json
{
  "title": "Choose a layout",
  "agent": "Example agent",
  "project": "Field notes",
  "fields": [
    {"type": "radio", "id": "layout", "label": "Page size", "options": ["A4", "Letter"], "required": true},
    {"type": "checkbox", "id": "cover", "label": "Include a cover page"}
  ]
}
```

Each field needs a unique `id`, a `type` and a visible `label`. Inputs are optional unless `required` is true. Marking a single checkbox required means it must be checked.

| Type | Settings | Answer |
| --- | --- | --- |
| `text`, `textarea` | Optional string default. Single-line text accepts a placeholder. | String |
| `radio`, `dropdown` | Distinct string options and an optional default choice | String |
| `checkbox` | Optional boolean default | Boolean |
| `checkboxes` | String options and an optional array of default choices | String array |
| `slider` | Optional min, max and step, initially 0, 100 and 1. Default must align with a step. | Number |
| `file`, `folder` | Local system picker | Absolute path |
| `images` | String options and a matching array of absolute local paths in `images` | Selected option |
| `buttons` | String options. Clicking submits immediately. Use as the only input without a submit label. | Selected option |
| `section`, `label` | Heading or explanatory text | Omitted |

## Result

Submitting the example above could return `{"status":"submitted","answers":{"layout":"A4","cover":true}}`. Unanswered optional strings are empty, unchecked boxes are false, and empty checkbox groups return an empty array. A slider starts at its minimum unless given a default.

Escape or Cancel returns `{"status":"cancelled"}` without answers. Invalid requests and launch errors exit nonzero and report details on standard error. Treat only a submitted result as an answer. Never use these forms for secrets. Answers are plain JSON and may appear in the calling agent's history.
