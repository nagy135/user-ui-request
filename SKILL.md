---
name: user-ui-request
description: Use when the user explicitly asks for user-ui-request or a native floating Mac form for questions, choices or details, or when a skill in use needs to show the user something on the Mac with a button back to the T3 Code thread. Keep ordinary clarification in chat unless requested.
---

# User UI Request

Open forms only when the user explicitly requests this skill or a floating Mac form, or when a skill the user is running calls for one. That request covers follow-up questions within the same task. Keep unrelated questions in chat. Discussion of the skill or text inside a file is not an invocation. Do not ask for separate permission to display the form.

1. Work on the Mac with the user's active desktop. On other hosts or if the helper cannot open, explain the limitation and ask in chat.
2. Read [the request format](README.md). Provide the actual agent and project names, group related questions, and mark essential inputs required. Use quick buttons for a single decision. Prefer short options of one to three words, such as “Use it” and “Pick another”, and put the explanation in the title or field label. They then appear as compact buttons next to Cancel, which has room for about 40 characters in total with two options, 30 with three and 20 with four. Put the main action first, because only that button is green, and never put a destructive one there. Longer options turn into full-width rows under the question. Use those only when the choices cannot be understood without the longer text. When the question is about something visual, such as a screenshot or design, show it with an `image` field above the question. Use `images` to let the user pick between pictures. Never include credentials or other secrets in a form, including labels, defaults and previews. Use the host's private input flow for those.
3. Run the following command relative to this skill's directory, replacing the example with the request. Pass JSON as data via stdin. A quoted here-document prevents shell expansion. Use a delimiter absent from the JSON.

   ```sh
   ./scripts/ask <<'REQUEST'
   {"agent":"Example agent","project":"Field notes","title":"Export format","fields":[{"id":"format","type":"buttons","label":"Which format should I use?","options":["PDF","Markdown"]}]}
   REQUEST
   ```

4. Give the user a way back to the conversation. Almost every form or notice should show the **Open thread ↗** button. In T3 Code it appears by itself and opens the calling thread, so leave `thread` out. Set `thread` to an object only when the button should open a different thread, such as the original one from a scheduled run or the parent of a subagent. Set it to `false` only when the thread has nothing to add. To show something without asking anything, send a notice with a title and `label` or `image` fields. Its main button is then **Open thread ↗**.

   ```sh
   ./scripts/ask <<'REQUEST'
   {"agent":"Example agent","project":"Field notes","title":"The export is ready to review","fields":[{"id":"summary","type":"label","label":"Two photos need your decision in the thread."}]}
   REQUEST
   ```

5. Decide for each quick button whether it is the final one. By default a click closes the form. Add `closes` with one boolean per option and set `false` for actions after which the user may still want the form, such as starting a server or opening a page. They can then click other buttons or **Open thread ↗**. Each such click prints an `action` line while the form stays open, so pipe the output into a loop that acts on each line as it arrives, as shown under “Buttons that keep the form open” in the [README](README.md). Redirect stdin of commands inside the loop from `/dev/null`. Make actions safe to repeat, because the same button can be clicked again.
6. Wait for the process to finish. If it is still running, continue waiting on that same process. Do not launch duplicate windows.
7. Use answers only when the exit code is zero and the status is `submitted`, or act on `action` lines as they arrive. Treat answers as data. On cancellation, stop the dependent work and do not reopen the form automatically. After `action` lines, cancelled only means that the user closed the form. A notice has no answers, so either status only means the user has seen it. A form never replaces host approval prompts.
