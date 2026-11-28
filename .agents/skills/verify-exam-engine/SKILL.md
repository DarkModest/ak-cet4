---
name: verify-exam-engine
description: Formally verify the ExamReducer and ExamController state-machine invariants in packages/cet4_core using TLA+/TLC via /statechart plus Dart engine regression tests. Reach for this before or after editing exam_reducer.dart, exam_controller.dart, session.dart, or ExamPaper.readingQuestionSubType.
---

# Verify Exam Engine

Formally verify the `ExamReducer` state machine (`packages/cet4_core/lib/src/engine/exam_reducer.dart`) against its TLA+ specification and code-level test suite.

## Why TLA+ / TLC

Unit tests verify scripted transitions, while TLC exhaustively checks all reachable command sequences and timeout interleavings (20,637 distinct states under bounded config) for pause-veil lock integrity, idempotent section submission, mistake-event deduplication, practice subtype isolation, out-of-order section wrapping, and elapsed-time consistency. Developers can run TLC locally with Java 11+ and `tla2tools.jar`.

## Sync-Commit SHA

- **Verified code baseline:** `334ddd3` (`git rev-parse HEAD` when model and code matched)
- Advance this SHA only after confirming the TLA+ model, code-to-model mapping, and Dart tests still match the code at the new commit (see `/maintain-formal-verification-skill`).

## Coverage Map

### Covered Files and Symbols

| Code Symbol | TLA+ Action / Variable | Guarantee |
|---|---|---|
| `ExamReducer.initialState` (`exam_reducer.dart`) | `Init` | Valid initial `RunningPhase`, `sectionOrder`, and `allowedSubtypes` across `StrictMockMode` and `PracticeMode`. |
| `ExamReducer.reduce` `PausedVeilPhase` guard (`exam_reducer.dart`) | `TogglePause`, `PausedNoOp` | While paused, only unlock restores `resumeTo`; all other commands leave answers, timers, submissions, and mistakes unchanged. |
| `ExamReducer._pickOption` (`exam_reducer.dart`) | `PickListening`, `PickReading` | Listening/reading updates respect `allowedSubtypes`, careful second-click deselect removes/clears, and `instantReveal` emits at most 1 mistake. |
| `ExamReducer._revealPracticeAnswer` (`exam_reducer.dart`) | `RevealPractice` | Only allowed in `PracticeMode` for allowed subtypes; respects `hasAudio` and emits at most 1 mistake per question. |
| `ExamReducer._jumpToSection` (`exam_reducer.dart`) | `JumpSection` | Cannot jump out of `sectionOrder` or into already-submitted sections in `StrictMockMode`. |
| `ExamReducer._tickElapsed` (`exam_reducer.dart`) | `Tick` | Advances section and running elapsed together; auto-submits cleanly upon hitting `strictSectionLimits`. |
| `ExamReducer._submitSection` (`exam_reducer.dart`) & `ExamController.restore` (`exam_controller.dart`) | `DoSubmit`, `SubmitCurrent` | Idempotent per section (`completedCount[s] <= 1`); wrap-scans remaining unsubmitted sections before `GradedPhase`; deduplicates mistakes against `revealed`; gates listening mistakes on `hasAudio`; reconciles `totalElapsed`. |
| `ExamPaper.readingQuestionSubType` (`paper.dart`) | `SubtypeOf` | Restricts reading questions to present `blankNums` / `statements` / `passages` memberships. |

### Bounds, Assumptions, and Exclusions

- **Model bounds (`ExamReducer.cfg`):** `Limit = 2` ticks per section; 3 sections (`writing`, `listening`, `reading`); 3 representative questions (`qL`, `qC`, `qK`); 3 initial mode/audio profiles (`StrictWithAudio`, `StrictNoAudio`, `PracticeCarefulNoAudioInstant`).
- **Exclusions:** `GrammarChecker` regex/Levenshtein rules, `ExamGrader` 710 rounding math, `MarkdownReportBuilder`, `PaperCorpusParser`, `ports/` adapters, `ToggleFlag`, `ToggleEliminate`, `ClearAllReadingSubSection`, and `UpdateDraftText` prose content.

## Properties Checked (Plain Sentences)

1. **`TypeOK`:** Every state variable remains within its valid domain across all reachable transitions.
2. **`IdempotentSectionSubmit`:** Submitting or timing out a section never completes the same section more than once (`completedCount[s] <= 1`).
3. **`AtMostOneMistakePerQuestion`:** A wrong question never emits more than one `MistakeRecordedEvent` within a single attempt, even when combining `instantReveal`, `RevealPracticeAnswer`, and final `SubmitAttempt`.
4. **`NoOutOfScopeListeningMistake`:** When `hasAudio` is false or `listening` is absent from `sectionOrder`, zero listening mistakes are recorded.
5. **`SubtypeGuardHolds`:** Reading questions outside `PracticeMode.readingSubTypes` can never be answered or revealed.
6. **`AllSectionsSubmittedWhenGraded`:** Transitioning to `GradedPhase` is impossible while any section in `sectionOrder` remains unsubmitted.
7. **`TotalElapsedMatchesSections`:** Upon grading, `totalElapsed` equals the sum of `sectionElapsed` across all scheduled sections.
8. **`NoDeadlock`:** Only `GradedDone` self-loops once `phase = "graded"`; no active running or paused state can deadlock.

## How to Rerun

1. Read every run with **`/statechart`** by name against `.agents/skills/verify-exam-engine/model/ExamReducer.tla` and `.agents/skills/verify-exam-engine/model/ExamReducer.cfg` (Mode 1 Verified TLC model). If the host has `JAVA` and `tla2tools.jar` installed instead of `mise`, ensure `JAVA` and `TLA2TOOLS` are exported in the environment before running `/statechart`.
2. Run the executable Dart engine contract suite from `packages/cet4_core`:
   ```powershell
   & "$env:LOCALAPPDATA\flutter_sdk\flutter\bin\dart.bat" test test/engine_test.dart
   ```
3. **Distinguishing code bugs from model drift:**
   - If `/statechart` reports a broken rule, replay its numbered counterexample path in `packages/cet4_core/test/engine_test.dart`. If Dart fails the same way, fix `exam_reducer.dart`; if Dart rejects the bad step, update `ExamReducer.tla` to match the real guard.
   - If `dart test test/engine_test.dart` fails while `/statechart` passes, `exam_reducer.dart` drifted from the modeled guards or invariants.
   - When intentionally changing `ExamReducer` state transitions, update `ExamReducer.tla` and `ExamReducer.cfg` first, verify with `/statechart`, update `exam_reducer.dart` and `engine_test.dart`, and then advance the Sync-Commit SHA.
