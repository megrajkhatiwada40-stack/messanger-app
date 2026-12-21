import { Router } from 'express';
import { prisma } from '../lib/prisma.js';
import { authMiddleware } from '../middleware/auth.js';

const r = Router();
r.use(authMiddleware);

// GET /api/conversations — list for current user with latest preview + unread
r.get('/', async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const participants = await prisma.participant.findMany({
      where: { userId: uid },
      include: {
        conversation: {
          include: {
            participants: { include: { user: { select: { id: true, username: true, email: true } } } },
            messages: { orderBy: { createdAt: 'desc' }, take: 1 },
          },
        },
      },
    });

    const out = await Promise.all(
      participants.map(async (p) => {
        const lastRead = p.lastReadMessageId;
        const unread = await prisma.message.count({
          where: {
            conversationId: p.conversationId,
            id: { gt: lastRead ?? 0 },
            senderId: { not: uid },
          },
        });
        const other = p.conversation.participants.find((x) => x.userId !== uid)?.user || null;
        const latest = p.conversation.messages[0] || null;
        return {
          id: p.conversation.id,
          isGroup: p.conversation.isGroup,
          name: p.conversation.name,
          createdAt: p.conversation.createdAt,
          updatedAt: p.conversation.updatedAt,
          participants: p.conversation.participants,
          latestMessage: latest,
          unreadCount: unread,
          otherParticipant: other,
        };
      })
    );

    out.sort((a, b) => new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime());
    res.json(out);
  } catch (e) {
    next(e);
  }
});

// POST /api/conversations — find-or-create 1-1
r.post('/', async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const { participantId, username } = req.body as { participantId?: number; username?: string };
    let target;
    if (participantId) target = await prisma.user.findUnique({ where: { id: Number(participantId) } });
    else if (username) target = await prisma.user.findUnique({ where: { username } });
    if (!target || target.id === uid) return res.status(400).json({ error: 'Invalid participant' });

    // Find existing 1-1: both participants, exactly 2, not group
    const candidates = await prisma.conversation.findMany({
      where: {
        isGroup: false,
        participants: { some: { userId: uid } },
      },
      include: { participants: true },
    });
    const existing = candidates.find(
      (c) => c.participants.length === 2 && c.participants.some((p) => p.userId === target!.id) && c.participants.some((p) => p.userId === uid)
    );
    if (existing) return res.json(existing);

    const conv = await prisma.conversation.create({
      data: {
        isGroup: false,
        participants: { create: [{ userId: uid }, { userId: target.id }] },
      },
      include: { participants: true },
    });
    res.status(201).json(conv);
  } catch (e) {
    next(e);
  }
});

// GET /api/conversations/:id/messages
r.get('/:id/messages', async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const convId = Number(req.params.id);
    // ensure participant
    const part = await prisma.participant.findUnique({ where: { userId_conversationId: { userId: uid, conversationId: convId } } });
    if (!part) return res.status(403).json({ error: 'Not a participant' });
    const limit = Math.min(Number(req.query.limit) || 50, 100);
    const cursor = req.query.cursor ? Number(req.query.cursor) : undefined;
    const msgs = await prisma.message.findMany({
      where: { conversationId: convId, ...(cursor ? { id: { lt: cursor } } : {}) },
      orderBy: { createdAt: 'desc' },
      take: limit,
      include: { sender: { select: { id: true, username: true } } },
    });
    res.json(msgs.reverse());
  } catch (e) {
    next(e);
  }
});

// PATCH /api/conversations/:id/read
r.patch('/:id/read', async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const convId = Number(req.params.id);
    const { lastReadMessageId } = req.body as { lastReadMessageId?: number };
    await prisma.participant.updateMany({
      where: { conversationId: convId, userId: uid },
      data: { lastReadMessageId: lastReadMessageId ?? null, lastReadAt: new Date() },
    });
    res.json({ ok: true });
  } catch (e) {
    next(e);
  }
});

export default r;
