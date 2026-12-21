import { Router } from 'express';
import { z } from 'zod';
import { unlink } from 'node:fs/promises';
import { mkdirSync } from 'node:fs';
import { randomUUID } from 'node:crypto';
import { extname } from 'node:path';
import multer from 'multer';
import { prisma } from '../lib/prisma.js';
import { authMiddleware } from '../middleware/auth.js';

const r = Router();
r.use(authMiddleware);

const STORY_TTL_MS = 24 * 60 * 60 * 1000;
const MAX_STORY_BYTES = 50 * 1024 * 1024;
const storySchema = z.object({ content: z.string().min(1).max(500) });
const types = ['TEXT', 'IMAGE', 'VIDEO'] as const;

mkdirSync('uploads', { recursive: true });
const upload = multer({
  storage: multer.diskStorage({
    destination: (_req, _file, cb) => cb(null, 'uploads'),
    filename: (_req, file, cb) => cb(null, `${Date.now()}-${randomUUID()}${extname(file!.originalname) || '.bin'}`),
  }),
  limits: { fileSize: MAX_STORY_BYTES },
});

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

const storyFields = { id: true, type: true, content: true, mediaUrl: true, durationMs: true, createdAt: true, expiresAt: true } as const;

// POST /api/stories
r.post('/', upload.single('file'), async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const type = String(req.body.type ?? 'TEXT').toUpperCase();
    const file = req.file;
    if (!types.includes(type as any)) return res.status(400).json({ error: 'Invalid story type' });

    let content: string | null = null;
    if (type === 'TEXT') {
      content = storySchema.parse({ content: req.body.content }).content;
    } else {
      if (!file) return res.status(400).json({ error: `${type} story requires a file` });
      const okMime = type === 'IMAGE' ? file.mimetype.startsWith('image/') : file.mimetype.startsWith('video/');
      if (!okMime) {
        await unlink(file.path).catch(() => {});
        return res.status(400).json({ error: `File must be ${type.toLowerCase()}` });
      }
    }

    let durationMs: number | null = null;
    if (req.body.durationMs != null && req.body.durationMs !== '') {
      durationMs = Math.min(Math.max(Number(req.body.durationMs), 3000), 90000);
    }

    const mediaUrl = file ? `/uploads/${file.filename}` : null;
    const story = await prisma.story.create({
      data: {
        userId: uid,
        type,
        content,
        mediaUrl,
        mediaPath: mediaUrl ? `uploads/${file!.filename}` : null,
        durationMs,
        expiresAt: new Date(Date.now() + STORY_TTL_MS),
      },
      select: storyFields,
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

    const mine = await prisma.story.findMany({
      where: { userId: uid, expiresAt: { gt: now } },
      orderBy: { createdAt: 'asc' },
      include: {
        user: { select: { id: true, username: true } },
        views: { include: { user: { select: { id: true, username: true } } }, orderBy: { viewedAt: 'desc' } },
      },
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
    for (const s of mine) {
      items.push({
        story: { id: s.id, type: s.type, content: s.content, mediaUrl: s.mediaUrl, durationMs: s.durationMs, createdAt: s.createdAt, expiresAt: s.expiresAt },
        author: { id: uid, username: s.user.username },
        isMine: true,
        viewed: false,
        viewsCount: s.views.length,
        viewers: s.views.map((v) => ({ userId: v.user.id, username: v.user.username, viewedAt: v.viewedAt })),
      });
    }
    for (const s of friends) {
      items.push({
        story: { id: s.id, type: s.type, content: s.content, mediaUrl: s.mediaUrl, durationMs: s.durationMs, createdAt: s.createdAt, expiresAt: s.expiresAt },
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
      story: { id: story.id, type: story.type, content: story.content, mediaUrl: story.mediaUrl, durationMs: story.durationMs, createdAt: story.createdAt, expiresAt: story.expiresAt },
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
    const story = await prisma.story.findUnique({ where: { id: storyId }, select: { userId: true, mediaPath: true } });
    if (!story) return res.status(404).json({ error: 'Story not found' });
    if (story.userId !== uid) return res.status(403).json({ error: 'Not the owner' });
    await prisma.story.delete({ where: { id: storyId } });
    if (story.mediaPath) await unlink(story.mediaPath).catch(() => {});
    res.json({ ok: true });
  } catch (e) {
    next(e);
  }
});

// Lazy expiry sweep: remove expired stories + files on server start.
(async () => {
  try {
    const expired = await prisma.story.findMany({ where: { expiresAt: { lt: new Date() } }, select: { id: true, mediaPath: true } });
    if (expired.length > 0) {
      await prisma.story.deleteMany({ where: { id: { in: expired.map((s) => s.id) } } });
      for (const s of expired) if (s.mediaPath) await unlink(s.mediaPath).catch(() => {});
    }
  } catch {
    // ignore — sweep is best-effort
  }
})();

export default r;