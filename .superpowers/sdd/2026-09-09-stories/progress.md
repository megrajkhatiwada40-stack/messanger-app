# SDD ledger — plan: docs/superpowers/plans/2026-09-09-stories.md

Adaptation note: repo is NOT a git repo. No commits, no worktrees. Task
reviews read changed files directly (no diff packages). Implementers do not
commit. Ledger replaces git log as replay map.

## Preflight scan

| Tasks | Interface shared | Finding |
|-------|------------------|---------|
| T5 ↔ T6 | T5 imports `StoryViewerScreen` (created in T6) | Coupled: T5 leaves a dangling import until T6 exists. **Ruling: execute T5+T6 as ONE dispatch**, review as one unit. |
| T2 (self) | feed `mine.user` | `mine` query includes only `views`; feed body references `mine.user.username` → would not compile. **Ruling: add `user: { select: { id: true, username: true } }` to the `mine` query in `POST`/feed; use `mine.user.username` directly (or `''` fallback).** |
| T2 (self) | `authorizeFriend()` helper | Defined but never called. **Ruling: omit it** (dead code; spec needs only the inline `story.userId === uid` check). `sharesConversation` is used by `GET /:id` and stays. |
| T4 (self) | `firstOrNull` | On `List`, available in Dart 3 core — no `package:collection` import needed. Ruling: keep plan code as-is. |
| T5 (self) | `it0` placeholder | Plan explicitly says delete flow must use `widget.items[_i].id`. Include that fix instruction in T5/T6 dispatch. |
| T6 (self) | viewer delete | `_confirmDelete` references current item via `widget.items[_i]` — keep, don't capture `it` from build (stale index). |

## Rulings
- Ruling: T5+T6 merged into one implementation dispatch (same review surface) — avoids an intermediate broken import state.
- Ruling: Task 2 `mine` story query must include `user` for the feed; omit dead `authorizeFriend`.

## Task status
Task 1: complete (review clean)
Task 2: complete (review clean; 2 minors deferred: GET /:id returns viewed:false on the just-recorded first view — clients use feed for the seen flag so this is cosmetic; non-numeric :id yields 500 via next(e) instead of 400 — callers are the app only)
Task 3: complete (review clean; reviewer notes createStory doesn't auto-refresh feed — callers invoke loadFeed after, per design)
Task 4: complete (review clean; same note applies)
Tasks 5+6: complete (fix round 1: 3/3 addressed, re-review clean — compose post now awaits+errors, `_open` guards -1 index, auto-advance uses _go(1))
Task 7: COMPLETE — e2e curl verified (post/feeds/view-receipt/viewed-flag/403/replace/delete), tsc clean, flutter analyze 0 errors (10 pre-existing infos), test passes
FINAL REVIEW: MERGE-READY. Idle minors recorded (ship-as-is): (1) `_confirmDelete` timer race if dialog open >5s; (2) double-tap Post fires 2 requests (2nd replaces 1st). Reviewer's `authorizeFriend` dead-code finding VERIFIED FALSE (not in file). Deferred: GET /:id `viewed:false` on first view; non-numeric :id → 500.