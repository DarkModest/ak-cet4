# Exam workspace and shortcuts

The exam workspace presents the active paper section, text editors or objective questions, section controls, question navigation, pause/resume, and submission. Keyboard shortcuts operate only when focus is not in an editable field.

## Sub-features

- `section-navigation` jumps among available `Writing`, `Listening`, `Reading`, and `Translation` sections.
- `objective-answer` picks answers and can eliminate options, clear them, flag questions, and step between questions.
- `focus-guard` prevents global exam shortcuts from stealing input while writing or translation is focused.
- `pause-veil` pauses and resumes the visible exam session.
- `draft-editor` saves writing and translation text into the active exam state.

## How to get to it (user POV)

- Choose a paper from the library, then select `Start Strict Mock` or `Start Practice`.
- Use the header section chips or `Ctrl+1` through `Ctrl+4` for Writing, Listening, Reading, and Translation.
- For objective questions, use `A`–`D` or `1`–`4` to pick; `Shift+A`–`Shift+D` or `Shift+1`–`Shift+4` to eliminate; `Backspace`/`Delete` to clear; arrows or `Enter` to step; `Shift+F` to flag; and `P` to pause/resume.
- Use the bottom-bar tooltips `Previous question`, `Next question`, `Flag question`, and `Clear answer`; the header exposes `Pause Exam` or `Resume` and `Back to Library`.

## Driving it with flutter test

Preconditions:

- Run the focused widget tests from `apps/ak_cet4` with package dependencies resolved.
- The existing tests start `AkCet4App` with paper fixtures and in-memory ports; these are behavior tests for their described fixtures rather than a native Windows run.

- **Listen answer/step/flag/clear/pause.** Run `flutter test --timeout 30s test/shortcuts_focus_test.dart --plain-name 'listening shortcuts pick, eliminate, clear, step, and pause'`. It sends digit and letter keys, arrows, Shift modifiers, Backspace/Delete, and `P`, then checks answer, elimination, flag, question, and pause state.
- **Editor focus guard.** Run the same file with `--plain-name 'focused writing editor isolates exam shortcuts'`. It focuses the visible `TextField`, sends exam keys and verifies the draft and running section are not stolen.
- **Strict text entry configuration.** Run with `--plain-name 'strict mock disables spellcheck in writing and translation'`; it checks both editors disable autocorrect, suggestions, and spellcheck.
- **Responsive layouts.** Run `flutter test --timeout 30s test/viewport_responsive_test.dart`; the tests exercise narrow/wide widget sizes and verify their asserted content and layout transitions.

## Gotchas

- Shortcuts are disabled while a `TextField` or `EditableText` has focus; remove focus before testing keyboard navigation.
- `P` can select paragraph P in match reading when that choice exists; otherwise it toggles the pause veil.
- A plain `F` can be a valid cloze word-bank option. `Shift+F` is the flag shortcut.
- `Ctrl+Enter` submits the attempt; use a disposable test session because grading changes the phase.
- In the narrow bottom bar, question pills are replaced by a question badge and `Jump to Question` sheet; the layout breakpoint is 720 px.
