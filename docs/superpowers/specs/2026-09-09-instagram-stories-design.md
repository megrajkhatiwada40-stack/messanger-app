# Instagram-style Stories Upgrade — Design

Date: 2026-09-09
Status: Approved (chat design, 2026-09-09)

## Goal

Make the existing Text Stories feature behave like Instagram Stories as closely as possible, without copying Instagram's branding or UI assets:

- Full-screen viewer, auto-progress with top progress bar.
- Profile image + username at the top.
- Tap right = next story, tap left = previous.
- Swipe left/right to move between different users' stories.
- Multiple stories per user play sequentially before moving to the next user.
- Progress pauses while the user holds/touches the screen.
- Image and video stories in addition to text.
- Explicit prev/next navigation stays.
- Viewer closes when the last story finishes.
- Correct story order preserved; stories marked as viewed.

## Decisions (confirmed with user)

- Media stored on **local disk** (`uploads/` on the API server, served statically). No cloud, no external dependencies.
- One **combined implementation plan** (viewer overhaul + media stack together).
- Media stories have **no captions** — media is just the file; text-only stories keep the existing centered composer.
- Story ordering stays `createdAt asc` per author (current behavior, stable order).

## Backend

### Schema (`prisma/schema.prisma`, `db push` applies)

Add to `Story`:

- `type          String   @default("TEXT")` — `TEXT` | `IMAGE` | `VIDEO`
- `mediaPath     String?` — server-relative storage path used for deletion
- `mediaUrl      String?` — public relative url (`/uploads/<file>`)
- `durationMs    Int?`    — video duration (set from client, clamped 3_000–90_000)

No unique constraint on `userId` (unchanged) — multiple active stories per user already supported.

### `src/routes/stories.ts`

- Add `multer` (single file, field name `file`); `express.json()` does not handle multipart, so the POST route uses `upload.single('file')`.
- `POST /api/stories`: optional file + fields `type`, `durationMs`. Validate:
  - `content` required if `type !== TEXT` is not supplied; allowed shapes:
    - `TEXT`: `content` 1–500 chars, no file.
    - `IMAGE` / `VIDEO`: file required (mime `image/*` / `video/*`), content optional and dropped (no captions).
  - `durationMs` only for VIDEO; clamp to [3000, 90000]; default 5000 for TEXT/IMAGE progress.
  - File saved to `uploads/<yyyyMMdd-HHmmss>-<rand>.<ext>`; store `mediaUrl = "/uploads/<name>"`.
  - Remove active-story replacement (already removed — multiple stories accumulate).
- `GET /api/stories/feed`: include new fields on each item (`type`, `mediaUrl`, `durationMs`). Mine and friends kept; ordering unchanged (`createdAt asc`).
- `GET /api/stories/:id`: include new fields.
- `DELETE /api/stories/:id`: also `fs.unlink` the stored file (best-effort).
- **Expiry sweep**: on module load, delete expired story rows and unlink their files (single pass, lazy; covers restarts).

### `src/app.ts`

- `app.use('/uploads', express.static('uploads'))`.

### Deferred minors carried over

- `GET /:id` returns `viewed:false` on first view (clients use feed flag). Ship-as-is.
- Non-numeric `:id` → 500. Ship-as-is.

## Frontend

### Dependencies (`pubspec.yaml`)

- `image_picker` (compose photo/video)
- `video_player` (video story playback + progress)
- (no new backend deps beyond `multer` + `@types/multer`)

### Model (`lib/data/models/story.dart`)

`StoryFeedItem` += `type`, `mediaUrl`, `durationMs` (parsed from feed/GET responses).

### API (`lib/data/api_service.dart`)

- New `createStoryMedia(Uint8List bytes, String filename, String type, int? durationMs)` — multipart via dio `FormData`.
- Existing `createStory(content)` for text unchanged.

### Provider (`lib/presentation/providers/story_provider.dart`)

- `createStory`/`createStoryMedia` branches; rest unchanged.
- `friends` grouped-by-author reps unchanged (viewer builds groups from `feed` directly).

### Compose (`story_compose_sheet.dart`)

- Source chooser row at top: **Text / Photo / Video**.
  - Text: current full-screen centered composer.
  - Photo/Video: `image_picker` gallery → preview thumbnail → Post. Upload via `createStoryMedia`.
- Post flow unchanged: pop on success, SnackBar on failure, sheet stays open. Controller lifecycle fix (StatefulWidget) retained.

### Viewer (`story_viewer_screen.dart`) — restructure

- Split `items` into **author groups** preserving order: `List<List<StoryFeedItem>> groups`.
- `PageView.builder` (horizontal) of per-author pages. Each page:
  - Header: avatar + username + relative time, delete (own), close, prev/next arrows (explicit nav).
  - **Progress segments**: one per story in the *current user's* group; filled/current = white, rest white24.
  - Content area per active story: Text (centered, current styling), Image (`Image.network`), or Video (`video_player`, auto-play, muted=fals, loop=false).
- **Timer logic**:
  - TEXT/IMAGE: 5s per story. VIDEO: progress follows `VideoPlayerController` position/duration (no timer; on complete → next).
  - Auto-advance; after the last story of the last user → pop.
  - Tap right half → next (advance within user; at group end → `PageController.nextPage` → next user's first story). Tap left half → previous (within user; at group start → previous page's last story).
  - Swipe left/right on the PageView moves between users directly.
- **Hold to pause**: `LongPressStart` pauses the timer (and video); `LongPressEnd`/touch-up resumes. Requires wrapping in a gesture detector that wins over the tap detector (long-press + tap handled by the same detector; standard `GestureDetector` onLongPressStart/onLongPressEnd + onTapUp).
- **View marking**: when a story becomes active and is a friend's unseen story → `viewStory(id)`; rep's `viewed` recompute in provider unchanged.
- Close when finished; shape `StoryViewerScreen({required items, required initialIndex})` stays compatible with `StoriesRow._open`. `initialIndex` is a flat feed index; the viewer maps it to `(groupIndex, storyIndex)` on open.

### Row (`stories_row.dart`)

- No functional change (grouped rings already in place); `_open` unchanged (passes feed index of the tapped author's first story).

## Error handling

- Upload failures: SnackBar, sheet stays open (existing pattern).
- Media longer than size clamp: client rejects pick (or server rejects) — server is source of truth; compose validates before upload.
- Unsupported media mime: 400 with message surfaced via SnackBar.
- Expired story accessed by url: served file may 404 — viewer ignores, advances.

## Testing

- Backend curl: text post, image post (multipart), video post, feed includes new fields, friend 403, delete removes file, expiry sweep removes expired rows+files.
- Frontend widget tests: update existing (viewer now page-structured) + add: multiple stories of one author appear sequentially before moving to next user; grouping still one ring per author.
- `flutter analyze`, `flutter test`, `npx tsc --noEmit`.

## Files touched

- `prisma/schema.prisma`, `src/routes/stories.ts`, `src/app.ts`, `package.json` (+ lockfile)
- `frontend/pubspec.yaml`, `lib/data/models/story.dart`, `lib/data/api_service.dart`, `lib/presentation/providers/story_provider.dart`, `lib/presentation/widgets/story_compose_sheet.dart`, `lib/presentation/screens/story_viewer_screen.dart`, `test/widget_test.dart`

## Out of scope

- Captions/music on media stories, stickers, direct-reply, seen-by counts per segment, camera capture UI, cloud storage.