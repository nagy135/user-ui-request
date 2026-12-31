# User UI Request

A macOS command that turns a JSON request into a floating, borderless SwiftUI form. It reads one request from standard input, waits for the person at the Mac, writes one JSON result to standard output and exits.

## Try it

Use macOS 14 or later with an unlocked local desktop and Swift installed through Xcode or the Command Line Tools. The launcher compiles the helper on first use and caches it under `~/Library/Caches/user-ui-request`.

```sh
scripts/ask --check < examples/details.json
scripts/ask < examples/details.json
scripts/ask < examples/quick.json
scripts/ask < examples/files.json
```

The first command validates the request without opening a window. Run `tests/check.sh` for the validation tests. The other commands each open one form. The examples only return answers. They leave the chosen files and folders untouched.

## Ask an agent

Link this checkout into your agent's skills directory as `user-ui-request`. Keep the whole directory together so the skill can find its launcher. In a new session, try one of these prompts.

- “Use $user-ui-request to let me pick a compact or full preview.”
- “Use $user-ui-request to ask for the report name, format and sections in one form.”
- “Use $user-ui-request to let me choose a photo, export folder and image quality.”

The request covers follow-ups on the same task. Cancellation ends the interaction. The helper has no background service and does not run commands from the request.

## Keyboard

Tab and Shift-Tab move between inputs. Space activates the focused choice or opens a file picker. Arrow keys move between choices, change dropdowns and adjust sliders. Quick buttons also accept 1 through 9. Clicking an optional radio or image choice a second time clears it.

Return submits a completed form. In a multiline field, Return adds a line and Command-Return submits. Click the required-field hint to jump to the first missing answer in a long form. Cancelling a file picker leaves the previous selection intact. Escape or Cancel in the form discards all answers.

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

Each field needs a unique `id`, a `type` and a visible `label`. Unknown keys are rejected. Inputs are optional unless `required` is true. Required text must contain a non-whitespace character. Marking a single checkbox required means it must be checked.

| Type | Settings | Answer |
| --- | --- | --- |
| `text`, `textarea` | Optional string `default` and `placeholder`. Use `textarea` for multiline text. | String |
| `radio`, `dropdown` | Distinct string options and an optional default choice | String |
| `checkbox` | Optional boolean default | Boolean |
| `checkboxes` | String options and an optional array of default choices | String array in option order |
| `slider` | Optional min, max and step, initially 0, 100 and 1. Default must align with a step. | Number |
| `file`, `folder` | Local system picker | Absolute path |
| `images` | String options and a matching array of absolute local paths in `images` | Selected option |
| `buttons` | String options. Clicking submits immediately. Use as the only input without a submit label. | Selected option |
| `section`, `label` | Heading or explanatory text | Omitted |

## Result

Submitting the example above could return `{"status":"submitted","answers":{"layout":"A4","cover":true}}`. Unanswered optional strings are empty, unchecked boxes are false, and empty checkbox groups return an empty array. A slider starts at its minimum unless given a default.

Escape or Cancel returns `{"status":"cancelled"}` without answers. Invalid requests and launch errors exit nonzero and report details on standard error. Treat only a submitted result as an answer. Never use these forms for secrets. Answers are plain JSON and may appear in the calling agent's history.
