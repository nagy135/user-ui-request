# User UI Request

A macOS command that turns a JSON request into a floating, borderless SwiftUI form. It reads one request from standard input, waits for the person at the Mac, writes one JSON result to standard output and exits. Buttons can also report clicks while the form stays open.

## Try it

Use macOS 15 or later with an unlocked local desktop and Swift installed through Xcode or the Command Line Tools. The launcher compiles the helper on first use and caches it under `~/Library/Caches/user-ui-request`.

```sh
scripts/ask --check < examples/details.json
scripts/ask < examples/details.json
scripts/ask < examples/quick.json
scripts/ask < examples/choices.json
scripts/ask < examples/files.json
scripts/ask < examples/notice.json
scripts/ask < examples/actions.json
scripts/ask < examples/image.json
```

The first command validates the request without opening a window. Run `tests/check.sh` for the validation tests. The other commands each open one form. The examples only return answers. They leave the chosen files and folders untouched.

## Ask an agent

Link this checkout into your agent's skills directory as `user-ui-request`. Keep the whole directory together so the skill can find its launcher. In a new session, try one of these prompts.

- “Use $user-ui-request to let me pick a compact or full preview.”
- “Use $user-ui-request to ask for the report name, format and sections in one form.”
- “Use $user-ui-request to let me choose a photo, export folder and image quality.”

The request covers follow-ups on the same task. Cancellation ends the interaction. The helper has no background service and does not run commands from the request.

## Keyboard

Tab and Shift-Tab move between inputs. Space activates the focused choice, enlarges the focused image or opens a file picker. Arrow keys move between choices, change dropdowns and adjust sliders. Quick buttons also accept 1 through 9. Clicking an optional radio or image choice a second time clears it.

Return submits a completed form. In a multiline field, Return adds a line and Command-Return submits. Click the required-field hint to jump to the first missing answer in a long form. Cancelling a file picker leaves the previous selection intact. Escape or Cancel in the form discards all answers.

### Switch between the form and other apps

Control-Option-Command-U (⌃⌥⌘U) moves the keyboard to the form from any app, for example after **Open thread ↗**. Press it again to return to the app. The form keeps your answers and the focused input, and shows the shortcut whenever another app has the keyboard. With several forms open, each press moves from the newest to the next older one and then back to the app. The shortcut only exists while a form is open and needs no macOS permission.

## Images

An `image` field shows a picture with its label as the caption. It asks nothing, so it also works next to quick buttons and in a notice. Images are at most 320 points tall in the form and small ones keep their size.

Click an image to enlarge it. In an `images` choice, use the button in the corner of the option. Pinch to zoom and scroll to move around. Pages more than three times as tall as wide open at a readable width and scroll. A click or any key closes the enlarged image without answering the form.

## Move the form

Drag the handle at the top middle to move the form out of the way.

## Back to the thread

When a T3 Code agent runs the helper, the form shows an **Open thread ↗** button that opens the calling conversation in T3 Code. Command-O does the same. The form stays open, so you can read the thread and then answer.

A request with only `label`, `section` and `image` fields and no `submit` label is a notice. Its main button is **Open thread ↗**, which Return also triggers. Opening the thread closes the notice with a submitted result and empty answers. Close or Escape returns cancelled.

The optional `thread` setting changes the button.

| `thread` | Button |
| --- | --- |
| Omitted | Opens the calling thread, found through `T3CODE_THREAD_ID` and the environment ID in `~/.t3` (or `T3CODE_HOME`). Outside T3 Code there is no button. |
| `{"environment": "…", "id": "…"}` | Opens that thread. Use the plain IDs that T3 Code's tools return. |
| `false` | No button |

`scripts/ask --check` prints the link the button would open as `thread`.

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
| `image` | Absolute local path of one picture in `path`, with the caption as `label`. See [Images](#images). | Omitted |
| `buttons` | String options, shown as [buttons or rows](#quick-buttons). Clicking submits immediately unless [`closes`](#buttons-that-keep-the-form-open) says otherwise. Use as the only input without a submit label. | Selected option |
| `section`, `label` | Heading or explanatory text | Omitted |

## Quick buttons

Options that fit in one row appear as compact buttons in the footer, next to Cancel. That is room for about 40 characters in total with two options, 30 with three and 20 with four. The first button is green and the others are gray, so put the main action first. If the options do not fit, all of them become full-width rows under the question. Use that for choices that need a longer explanation.

## Buttons that keep the form open

Give a `buttons` field a `closes` array with one boolean per option. `true` submits and closes the form, which is the default. `false` reports the click and leaves the form open, so the other buttons and **Open thread ↗** still work. Used buttons get a check mark and can be clicked again.

```json
{"type": "buttons", "id": "action", "label": "What should I do?", "options": ["Open the export", "Delete the draft and finish"], "closes": [false, true]}
```

Each click on a button that stays open writes one line immediately, for example `{"answers":{"action":"Open the export"},"status":"action"}`. The last line is the usual submitted or cancelled result. Here Cancel is labelled Close and only means that the form was closed. The helper never runs the action itself. Read the lines as they arrive and act on each one.

```sh
scripts/ask < examples/actions.json | while IFS= read -r line; do
  case $line in
    *'"status":"cancelled"'*) echo 'Closed' ;;
    *'"action":"Open the export"'*) echo 'Opening' ;;
    *'"action":"Delete the draft and finish"'*) echo 'Finishing' ;;
  esac
done
```

## Result

Submitting the example above could return `{"status":"submitted","answers":{"layout":"A4","cover":true}}`. Unanswered optional strings are empty, unchecked boxes are false, and empty checkbox groups return an empty array. A slider starts at its minimum unless given a default.

Escape or Cancel returns `{"status":"cancelled"}` without answers. Invalid requests and launch errors exit nonzero and report details on standard error. Treat only a submitted result as an answer. Never use these forms for secrets. Answers are plain JSON and may appear in the calling agent's history.
