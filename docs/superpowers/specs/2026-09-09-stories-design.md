# Text Stories — Design

Date: 2026-09-09
Status: Approved (chat)

## Goal

Users can post text-only stories visible only to friends. A story expires 24 hours after posting. Authors can see who viewed their story.

- **Friend** = a user with whom you share a conversation (1:1 or otherwise). Reuses existing `Conversation`/`Participant` data. No friend-request system.
- **Story** = one piece of text, one active story per user. Posting a new story replaces the previous one.
- **Ephemeral**: story visible for 24h from creation; expired stories are filtered out at query time (no cleanup job).

## Data model

Add to `prisma/schema.prisma`:

```prisma
model Story {
  id        Int        @id @default(autoincrement())
  userId    Int
  content   String
  createdAt DateTime   @default(now())
  expiresAt DateTime
  user      User       @relation(fields: [userId], references: [id], onDelete: Cascade)
  views     StoryView[]
  @@index([userId, expiresAt])
}

model StoryView {
  id       Int      @id @default(autoincrement())
  storyId  Int
  userId   Int
  viewedAt DateTime @default(now())
  story    Story    @relation(fields: [storyId], references: [id], onDelete: Cascade)
  user     User     @relation(fields: [userId], references: [id], onDelete: Cascade)
  @@unique([storyId, userId])
  @@index([storyId])
}
```

`User` gets `stories Story[]` and `storyViews StoryView[]` relations.
`expiresAt = createdAt + 24h` set at creation. Apply with `prisma db push`.

## Backend

New router `src/routes/stories.ts`, mounted at `/api/stories`, all routes JWT-protected (`authMiddleware`). Zod validation throughout; errors via `next(e)` (existing error middleware).

### `POST /api/stories`
Body: `{ content: string, 1..500 chars }`.
- Delete the author's existing active story (if any) — cascade removes its views.
- Create new story with `expiresAt = now + 24h`.
- Returns `{ id, content, createdAt, expiresAt, views: [] }`.

### `GET /api/stories/feed`
Returns the viewer's own active story (if any) **plus** the active story of every friend.
- Friend set: every `userId` that shares at least one conversation with the viewer, excluding the viewer.
- Non-expired only: `expiresAt > now`.
- Response: `{ items: [{ story: {id, content, createdAt, expiresAt}, author: {id, username}, isMine, viewed, viewsCount, viewers: [{userId, username, viewedAt}] }] }`
  - Own story: `isMine: true`, `viewsCount` + `viewers` populated.
  - Friend story: `isMine: false`, `viewed` = whether the viewer has a `StoryView`; `viewers` omitted (or empty) to keep payload small.
- Order: oldest first.

### `GET /api/stories/:id`
View a story. Authorization: the story owner always; otherwise the viewer must share a conversation with the owner.
- If the viewer is not the owner and has no `StoryView` yet → upsert one (unique `[storyId, userId]`), timestamp now.
- Returns the story + `author {id, username}`, `isMine`, and for the owner also `viewers: [{userId, username, viewedAt}]` + `viewsCount`.
- 404 if story missing or expired.

### `DELETE /api/stories/:id`
Owner only. Deletes the story; cascade removes views.

## Frontend

### StoryProvider (`lib/presentation/providers/story_provider.dart`)
`ChangeNotifier`, registered in `main.dart` MultiProvider after `ChatProvider`.
- State: `List<StoryFeedItem> feed`, `bool loading`.
- Methods:
  - `Future<void> loadFeed()`
  - `Future<Map?> createStory(String content)` — returns server story or `null` on error (error surfaced via simple `lastError` string).
  - `Future<void> deleteStory(int id)`
  - `Future<Map?> viewStory(int id)` — returns story payload (with viewers if mine) or `null`.
- On `viewStory`, if returned story is from `feed`, mark it `viewed`/refresh locally; caller refreshes feed on return anyway.

### Models (`lib/data/models/story.dart`)
`StoryFeedItem` with `story {id, content, createdAt, expiresAt}`, `author {id, username}`, `isMine`, `viewed`, `viewsCount`, `viewers` (list of `{id, username, viewedAt}`). Light `fromJson`.

### ApiService additions
`createStory(content)`, `getStoryFeed()`, `viewStory(id)` (returns story map), `deleteStory(id)`.

### StoriesRow (`lib/presentation/widgets/stories_row.dart`)
Horizontal, scrollable pinned above the conversation list in `ConversationListScreen`.
- Own ring first:
  - No active story → dashed/outline ring with `+` ("Add story").
  - Active story → gradient ring with own avatar; small badge with view count.
- Friends with active stories → `AppAvatar` inside a gradient ring if unseen; plain gray ring if already viewed.
- Tap own ring → if story exists open viewer; else compose.
- Refresh: `loadFeed()` on init of the screen; reload on return from compose/viewer.

### Compose (`StoryComposerSheet` — `lib/presentation/widgets/story_compose_sheet.dart`)
`showModalBottomSheet`: gradient header, multiline `TextField` (max 500, char counter), Post button that calls `createStory`, closes on success, re-renders ring. Cancel/close on dismiss.

### StoryViewerScreen (`lib/presentation/screens/story_viewer_screen.dart`)
Full-screen, pushes over Messages. Receives the padded feed list of friends (and optionally own story) + start index.
- Author header (avatar + username + relative time), X close (top-right), gradient background, story text centered (`Hero`-less, plain).
- Tap right half → next story; tap left half → prev. Auto-advance 5s per story; closing the last story pops back.
- On displaying a friend's story → `viewStory(id)` (marks seen server-side + locally).
- Own story: shows "Viewed by" row of viewer avatars (from the returned payload).
- Closing pops back; Messages screen refreshes feed.

### Messages screen
Insert `StoriesRow` at top of the `Scaffold` body above the list (only when authed), with `loadFeed()`.

## Testing
- Backend: manual curl flow — register A+B, create conversation, A posts story, B's feed shows it, B views (viewer logged), A's own feed shows views, B cannot see after delete/A repost replaces; expired filter simulated by short expiry in a dev check (manually backdated row) — keep assertions in the plan.
- Frontend: `flutter analyze` clean (0 errors), `flutter test` passes.
- End-to-end manual on emulator: post story, see ring, open viewer, mark seen, viewed-by list.

## Explicitly not in scope
- Real-time story updates via socket (pull-to-refresh / return-refresh only).
- Multiple concurrent stories per user.
- Images/media in stories.
- Notifications for new stories.
- View "seen" ordering/first-vs-last viewer UX (see viewers by recent viewedAt order).