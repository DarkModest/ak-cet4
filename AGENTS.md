# AK-CET4 Repository Rules

## Workflow rules

1. Commit every completed `feat`, `fix`, `test`, or `chore` change directly with `git commit` after running its verification commands. Never leave verified changes uncommitted in the working tree unless the user explicitly asks to hold them. For small fixes to the immediately preceding unpushed commit on the same topic, amend that commit (`git commit --amend`) instead of creating duplicate follow-up commits.
2. In the final reply for any committed change, report each commit on its own first line without a trailing period: Commit <N> (`<sha>`)(<files> file[s], `+<ins>/-<del>`): `<full commit message>` (e.g. Commit 1 (`0958291`)(1 file, `+1/-1`): `chore(workflow): format commit report header with markdown code spans`), followed by modified files and summary on subsequent lines.
3. Keep `packages/cet4_core/test/baseline_results.json` as the single source of truth for v1.3.1 golden values. Never duplicate expected scores or grammar error lists as bare literals in tests.
4. Retain a verbatim `tlc.out` receipt under `.agents/skills/verify-exam-engine/receipts/` whenever updating `ExamReducer.tla` or state-count claims in `.agents/skills/verify-exam-engine/SKILL.md`.
5. Never hardcode user-specific or machine-specific absolute paths; always use repo-relative paths and system or environment variables (`PATH`, `LOCALAPPDATA`, `FLUTTER_ROOT`, `AK_CET4_CACHE_ROOT`, etc.).
6. Always create an isolated git worktree under `../ak-cet4.worktrees/<branch>` (sibling `ak-cet4.worktrees` directory relative to the repo root) before making any repository edits, whether single-agent or parallel. Name branches `feat/<slug>`, `fix/<slug>`, `test/<slug>`, or `chore/<slug>`. Perform all edits, verification, and commits inside that worktree, then land verified commits onto `main` and remove the temporary worktree unless the user asks to keep the branch separate.

## Rule enforcement table

| Rule | Enforcer | Level |
|---|---|---|
| Create an isolated worktree under `../ak-cet4.worktrees/<branch>` before any edit | `AGENTS.md` workflow rule + `git worktree list` check before editing | Docs / Agent rule (pre-edit worktree boundary) |
| Commit verified `feat`/`fix` work and report line delta, summary, and commit message | `AGENTS.md` workflow rule + `git status` clean check before closing | Docs / Agent rule (post-edit commit is an agent workflow boundary) |
| Golden scores and grammar expectations come from `baseline_results.json` | [e2e_corpus_golden_test.dart](packages/cet4_core/test/e2e_corpus_golden_test.dart) and [grading_test.dart](packages/cet4_core/test/grading_test.dart) parse `test/baseline_results.json` at runtime | Behavioral test |
| Bilibili audio fetcher fails over across `backupUrl` and higher-bandwidth streams | [bili_audio_fetcher_test.dart](apps/ak_cet4/test/bili_audio_fetcher_test.dart) and live [verify_bili_playback.dart](apps/ak_cet4/tool/verify_bili_playback.dart) | Behavioral test + live receipt |
| `ExamReducer` state-machine invariants and state count match code | `dart test test/engine_test.dart` + `/statechart` TLC check recorded in `.agents/skills/verify-exam-engine/receipts/tlc.out` | Formal model check + behavioral test |
| Corpus schema and Flutter asset parity | `python tools/paper-pipeline/validate_corpus.py --strict` and `python tools/sync_assets.py --check` | Scripted gate |
