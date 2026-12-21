# Task 2 Report: Backend `/api/stories` routes

## What was implemented

Created `src/routes/stories.ts` implementing the 4 endpoints per the brief, with the two controller rulings applied:

1. **Added `user` to the `mine` story feed query's `include`** and used `mine.user.username` for the feed's own-story author (`src/routes/stories.ts:80-81,98`). This fixes the "would not compile" issue where the brief referenced `mine.user.username` without including `user`.
2. **Deleted the dead `authorizeFriend(...)` helper** (never called). Kept `sharesConversation(...)`, which `GET /:id` uses for friend authorization.

Endpoints:
- `POST /api/stories` — body `{content}` (zod: min 1, max 500) → replaces any active story for the user, creates with TTL 24h → 201 `{story}`.
- `GET /api/stories/feed` — own story (isMine) + friends' active stories (viewed flag via `views: { where: { userId: uid }, take: 1 }`).
- `GET /api/stories/:id` — returns item shape, records a `StoryView` (upsert) if viewer is not owner, 403 for non-friends, 404 for missing/expired.
- `DELETE /api/stories/:id` — owner-only, `{ok: true}`, 404/403 otherwise.

Mounted in `src/app.ts` at `/api/stories` (import + `app.use`).

## tsc --noEmit

Clean (no output, exit 0).

## curl verification

Server: `npx tsx src/server.ts` on port 3000. Users alice(1), bob(2), audit_test(5), pw `secret123`.

**Tokens**: all three logins returned a token.

**alice post → story id 1:**
```
{"story":{"id":1,"content":"hello from alice","createdAt":"2026-09-09T10:18:42.474Z","expiresAt":"2026-09-10T10:18:42.473Z"}}
```

**bob feed (viewed false):**
```
{"items":[{"story":{...},"author":{"id":1,"username":"alice"},"isMine":false,"viewed":false,"viewsCount":0,"viewers":[]}]}
```

**audit_test feed** also showed alice's story (viewed false). Own-story author correctly `"username":"alice"` on both.

**bob views story 1** → returns item, `isMine:false`, view recorded.

**alice feed after bob view (viewsCount 1, viewer bob):**
```
{"items":[{"story":{"id":1,...},"author":{"id":1,"username":"alice"},"isMine":true,"viewed":false,"viewsCount":1,"viewers":[{"userId":2,"username":"bob","viewedAt":"2026-09-09T10:18:42.527Z"}]}]}
```

**bob feed after viewing (viewed true):**
```
... "isMine":false,"viewed":true, ...
```

**Non-friend rejection:** audit_test posted story id 2. `bob GET /api/stories/2` → **403**.

**audit_test own feed** showed own story (isMine true) + alice's story (isMine false) — correct.

**Replace:** alice repost → new story id 3; old id 1 now returns **404**.

**Delete:** alice `DELETE /api/stories/3` → `{"ok":true}`; story 3 now returns **404**.

## Cleanup

- `DELETE FROM "Story";` → `DELETE 1` (one remaining story row purged).
- Server killed via `lsof -ti:3000 | xargs kill`.

## Files changed

- `src/routes/stories.ts` (created)
- `src/app.ts` (import + mount)

## Issues / concerns

None. All endpoints behaved per spec; both controller rulings applied cleanly and `tsc --noEmit` is clean.
