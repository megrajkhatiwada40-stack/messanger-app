### Task 2: Backend `/api/stories` routes

**Files:**
- Create: `src/routes/stories.ts`
- Modify: `src/app.ts`

**Interfaces:**
- Consumes: `prisma` from `../lib/prisma.js`, `authMiddleware` from `../middleware/auth.js`.
- Produces: router default-exported, mounted at `/api/stories`.
  - `POST /api/stories` body `{content}` → `{story: {id, content, createdAt, expiresAt}}` (201).
  - `GET /api/stories/feed` → `{items: [...]}` where each item is `{story: {id, content, createdAt, expiresAt}, author: {id, username}, isMine, viewed, viewsCount, viewers}`. `viewsCount`/`viewers` only meaningful for own story (always present, 0/[] otherwise is fine).
  - `GET /api/stories/:id` → same item shape as feed (viewer list incl. for own story). Records a `StoryView` if viewer is not the owner and none exists yet.
  - `DELETE /api/stories/:id` → `{ok: true}`.

- [ ] **Step 1: Create `src/routes/stories.ts`**

```ts
import { Router } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma.js';
import { authMiddleware } from '../middleware/auth.js';

const r = Router();
r.use(authMiddleware);

const STORY_TTL_MS = 24 * 60 * 60 * 1000;
const storySchema = z.object({ content: z.string().min(1).max(500) });

async function friendUserIds(uid: number): Promise<number[]> {
  const parts = await prisma.participant.findMany({ where: { userId: uid }, select: { conversationId: true } });
  const convIds = [...new Set(parts.map((p) => p.conversationId))];
  if (convIds.length === 0) return [];
  const friends = await prisma.participant.findMany({
    where: { conversationId: { in: convIds }, userId: { not: uid } },
    select: { userId: true },
  });
  return [...new Set(friends.map((f) => f.userId))];
}

async function sharesConversation(a: number, b: number): Promise<boolean> {
  const mine = await prisma.participant.findMany({ where: { userId: a }, select: { conversationId: true } });
  const convIds = mine.map((p) => p.conversationId);
  if (convIds.length === 0) return false;
  const hits = await prisma.participant.count({
    where: { conversationId: { in: convIds }, userId: b },
  });
  return hits > 0;
}

function authorizeFriend(uid: number, story: { userId: number }): boolean {
  return story.userId === uid;
}

// POST /api/stories
r.post('/', async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const { content } = storySchema.parse(req.body);
    const active = await prisma.story.findFirst({ where: { userId: uid, expiresAt: { gt: new Date() } } });
    if (active) await prisma.story.delete({ where: { id: active.id } });
    const story = await prisma.story.create({
      data: { userId: uid, content, expiresAt: new Date(Date.now() + STORY_TTL_MS) },
      select: { id: true, content: true, createdAt: true, expiresAt: true },
    });
    res.status(201).json({ story });
  } catch (e) {
    next(e);
  }
});

// GET /api/stories/feed
r.get('/feed', async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const now = new Date();
    const friendIds = await friendUserIds(uid);

    const mine = await prisma.story.findFirst({
      where: { userId: uid, expiresAt: { gt: now } },
      include: { views: { include: { user: { select: { id: true, username: true } } }, orderBy: { viewedAt: 'desc' } } },
    });

    const friends = friendIds.length
      ? await prisma.story.findMany({
          where: { userId: { in: friendIds }, expiresAt: { gt: now } },
          orderBy: { createdAt: 'asc' },
          include: {
            user: { select: { id: true, username: true } },
            views: friendIds.length ? { where: { userId: uid }, take: 1 } : undefined,
          },
        })
      : [];

    const items = [];
    if (mine) {
      items.push({
        story: { id: mine.id, content: mine.content, createdAt: mine.createdAt, expiresAt: mine.expiresAt },
        author: { id: uid, username: mine.user ? mine.user.username : '' },
        isMine: true,
        viewed: false,
        viewsCount: mine.views.length,
        viewers: mine.views.map((v) => ({ userId: v.user.id, username: v.user.username, viewedAt: v.viewedAt })),
      });
    }
    for (const s of friends) {
      items.push({
        story: { id: s.id, content: s.content, createdAt: s.createdAt, expiresAt: s.expiresAt },
        author: { id: s.userId, username: s.user.username },
        isMine: false,
        viewed: s.views.length > 0,
        viewsCount: 0,
        viewers: [],
      });
    }
    res.json({ items });
  } catch (e) {
    next(e);
  }
});

// GET /api/stories/:id
r.get('/:id', async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const storyId = Number(req.params.id);
    const story = await prisma.story.findUnique({
      where: { id: storyId },
      include: {
        user: { select: { id: true, username: true } },
        views: { include: { user: { select: { id: true, username: true } } }, orderBy: { viewedAt: 'desc' } },
      },
    });
    if (!story || story.expiresAt <= new Date()) return res.status(404).json({ error: 'Story not found' });
    const mine = story.userId === uid;
    if (!mine && !(await sharesConversation(uid, story.userId)))
      return res.status(403).json({ error: 'Not a friend' });

    if (!mine) {
      await prisma.storyView.upsert({
        where: { storyId_userId: { storyId, userId: uid } },
        update: {},
        create: { storyId, userId: uid },
      });
    }

    res.json({
      story: { id: story.id, content: story.content, createdAt: story.createdAt, expiresAt: story.expiresAt },
      author: { id: story.userId, username: story.user.username },
      isMine: mine,
      viewed: !mine ? story.views.some((v) => v.userId === uid) : false,
      viewsCount: story.views.length,
      viewers: mine ? story.views.map((v) => ({ userId: v.user.id, username: v.user.username, viewedAt: v.viewedAt })) : [],
    });
  } catch (e) {
    next(e);
  }
});

// DELETE /api/stories/:id
r.delete('/:id', async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const storyId = Number(req.params.id);
    const story = await prisma.story.findUnique({ where: { id: storyId }, select: { userId: true } });
    if (!story) return res.status(404).json({ error: 'Story not found' });
    if (story.userId !== uid) return res.status(403).json({ error: 'Not the owner' });
    await prisma.story.delete({ where: { id: storyId } });
    res.json({ ok: true });
  } catch (e) {
    next(e);
  }
});

export default r;
```

- [ ] **Step 2: Mount in `src/app.ts`**

Add after conversations import and mount:

```ts
import storiesRoutes from './routes/stories.js';
// ...
app.use('/api/stories', storiesRoutes);
```

- [ ] **Step 3: Typecheck**

Run: `npx tsc --noEmit`. Expected: clean.

- [ ] **Step 4: Verify endpoint flow with curl**

Start server: `npx tsx src/server.ts` (background). Test users already exist: alice (id 1), bob (id 2), audit_test (id 5) — password `secret123`. alice↔bob share conversation 1; alice↔audit_test share conversation 3; bob↔audit_test do NOT share.

```bash
TA=$(curl -s -X POST localhost:3000/api/auth/login -H 'Content-Type: application/json' -d '{"emailOrUsername":"alice","password":"secret123"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
TB=$(curl -s -X POST localhost:3000/api/auth/login -H 'Content-Type: application/json' -d '{"emailOrUsername":"bob","password":"secret123"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
TX=$(curl -s -X POST localhost:3000/api/auth/login -H 'Content-Type: application/json' -d '{"emailOrUsername":"audit_test","password":"secret123"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
echo "-- alice posts story --"
SID=$(curl -s -X POST localhost:3000/api/stories -H "Authorization: Bearer $TA" -H 'Content-Type: application/json' -d '{"content":"hello from alice"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["story"]["id"])')
echo "story id $SID"
echo "-- bob feed shows it (isMine false, viewed false) --"
curl -s localhost:3000/api/stories/feed -H "Authorization: Bearer $TB"
echo; echo "-- audit_test feed: also shows alice story --"
curl -s localhost:3000/api/stories/feed -H "Authorization: Bearer $TX"
echo; echo "-- bob views alice story --"
curl -s localhost:3000/api/stories/$SID -H "Authorization: Bearer $TB"
echo; echo "-- alice feed: viewsCount 1, viewer bob --"
curl -s localhost:3000/api/stories/feed -H "Authorization: Bearer $TA"
```

Expected output checks: bob's first feed shows `"viewed":false`; after viewing, alice's feed item shows `"viewsCount":1` and `"viewers":[{... "bob"}]`.

Then test non-friend rejection (bob should never see audit_test's story):

```bash
XID=$(curl -s -X POST localhost:3000/api/stories -H "Authorization: Bearer $TX" -H 'Content-Type: application/json' -d '{"content":"audit story"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["story"]["id"])')
echo "-- bob tries to view audit_test story (expect 403) --"
curl -s -o /dev/null -w '%{http_code}' localhost:3000/api/stories/$XID -H "Authorization: Bearer $TB"
```

Expected: `403`.

Replace/expire/delete checks:

```bash
echo "-- alice reposts (old story replaced) --"
curl -s -X POST localhost:3000/api/stories -H "Authorization: Bearer $TA" -H 'Content-Type: application/json' -d '{"content":"second story"}' >/dev/null
curl -s -o /dev/null -w 'old story now %{http_code}\n' localhost:3000/api/stories/$SID -H "Authorization: Bearer $TA"
echo "-- alice deletes own story --"
curl -s -X DELETE localhost:3000/api/stories/$SID -H "Authorization: Bearer $TA"
```

Expected: old story id returns `404` after repost (or after delete). Cleanup: delete any remaining test stories (query `psql`: `DELETE FROM "Story" WHERE "userId" IN (1,2,5);`), then kill the server (`lsof -ti:3000 | xargs kill`).

---

