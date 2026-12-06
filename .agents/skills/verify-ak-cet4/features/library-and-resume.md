# Library and resume

The library searches and filters the bundled paper collection, opens a session launcher, and offers resume or discard when a persisted active session is available.

## Sub-features

- `library-search` filters by title, session, or paper ID (`session` values use dots like `2024.06`, while `id` uses underscores like `2024_06_1`).
- `library-tabs` switches between `Papers (N)` (total papers), `Mistakes (N)` (unmastered mistakes only), and `History (N)` (saved attempts).
- `session-launch` opens a paper's session launcher and starts `Start Strict Mock`, `Start Practice`, or `Pre-fetch Audio` (when the paper has listening).
- `session-resume` returns to the active paper and restores saved section and draft.
- `session-discard` removes a pending session from storage.

## How to get to it (user POV)

- Search using the library field with hint `Search by title, session (e.g. 2024_06), or paper id...`; clear it with tooltip `Clear search`, or filter with `All`, `Legacy`, and descending year chips.
- Choose the `Papers (N)`, `Mistakes (N)`, or `History (N)` tab, or adjust `A-`, `A+`, and light/dark theme controls in the top bar.
- Select a paper card (showing badges like `legacy`, `No Listening`, `Shared Audio`, `No Keys`, `<N> warning`) by its visible title; choose `Start Strict Mock`, optionally tap `Pre-fetch Audio`, or configure `Practice Builder` and choose `Start Practice`.
- Leave an active exam using the header tooltip `Back to Library`; choose `Resume` or `Discard` in the in-progress banner.

## Driving it with flutter test

Preconditions:

- From the repo root, use a new `$RunId` and run `.agents/skills/verify-ak-cet4/scripts/verify.ps1 launch`, then `doctor`.
- The real-assets run uses a 1440×1000 widget viewport, temp data directory, and isolated disk SQLite file.

- **Real paper launch, edit, exit, and resume.** Run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .agents/skills/verify-ak-cet4/scripts/verify.ps1 drive -RunId $RunId`. The driver finds real paper `2016_06_1`, selects its visible card, taps `Start Strict Mock`, enters text in `Your Composition`, taps tooltip `Back to Library`, and taps `Resume`. Passing assertions require the `Part I · Writing` workspace and typed draft after restore. `evidence.json` also includes the read-back `active_sessions` database row.
- **Search/filter and tabs regression.** From `apps/ak_cet4`, run `flutter test --timeout 30s test/library_results_flow_test.dart --plain-name 'search, legacy and session chips filter the paper list'`. It checks `Clear search`, `Legacy`, `All`, and `2024` filters against that test's synthetic papers.
- **Resume/discard regression.** Run the same file with `--plain-name 'Resume restores the active session cleanly'` or `--plain-name 'Discard clears the pending session from storage'`. The first expects the visible banner's `Resume` action to restore the writing draft; the second expects the banner gone and the stored snapshot null. These focused tests use in-memory test storage, not the end-to-end disk DB proof.

## Gotchas

- The whole paper collection is represented in a scrolling library; scroll the selected paper into view before tapping it.
- The card opens a session launcher; starting the session requires the distinct `Start Strict Mock` or `Start Practice` button.
- Search matching includes title, session, and paper ID. Clear search before asserting the unfiltered list.
- The headless proof database is isolated from the normal app data. Do not infer native application's default database behavior from the temporary test database.
- Test fixtures in `library_results_flow_test.dart` are synthetic; the shipped verification drive separately loads the real `papers_index.json` and paper `.txt` asset.
