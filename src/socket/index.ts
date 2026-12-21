import type { Server } from 'socket.io';
import { verifyToken } from '../lib/jwt.js';
import { prisma } from '../lib/prisma.js';

export const setupSocket = (io: Server) => {
  const online = new Map<number, Set<string>>();

  io.use((socket, next) => {
    try {
      const token = (socket.handshake.auth as any)?.token;
      if (!token) return next(new Error('No token'));
      const payload = verifyToken(token);
      (socket as any).userId = payload.userId;
      next();
    } catch {
      next(new Error('Unauthorized'));
    }
  });

  io.on('connection', (socket) => {
    const uid = (socket as any).userId as number;
    if (!online.has(uid)) online.set(uid, new Set());
    online.get(uid)!.add(socket.id);
    socket.join(`user:${uid}`);
    io.emit('presence:update', { userId: uid, online: true });
    // send current online list to newcomer
    socket.emit('presence:list', Array.from(online.keys()));

    socket.on('join_conversation', (id: number) => {
      socket.join(`conversation:${id}`);
    });

    socket.on('leave_conversation', (id: number) => {
      socket.leave(`conversation:${id}`);
    });

    socket.on('typing:start', ({ conversationId }: { conversationId: number }) => {
      socket.to(`conversation:${conversationId}`).emit('typing:update', { conversationId, userId: uid, isTyping: true });
    });

    socket.on('typing:stop', ({ conversationId }: { conversationId: number }) => {
      socket.to(`conversation:${conversationId}`).emit('typing:update', { conversationId, userId: uid, isTyping: false });
    });

    socket.on('send_message', async ({ conversationId, content }: { conversationId: number; content: string }, ack?: (msg: any) => void) => {
      try {
        const trimmed = String(content||'').trim();
        if (!trimmed) {
          if (ack) ack({ error: 'Message cannot be empty' });
          return;
        }
        if (trimmed.length > 2000) {
          if (ack) ack({ error: 'Message too long' });
          return;
        }
        const part = await prisma.participant.findUnique({
          where: { userId_conversationId: { userId: uid, conversationId } },
        });
        if (!part) {
          if (ack) ack({ error: 'Not a participant' });
          return;
        }
        const msg = await prisma.message.create({
          data: { conversationId, senderId: uid, content: trimmed },
          include: { sender: { select: { id: true, username: true } } },
        });
        await prisma.conversation.update({ where: { id: conversationId }, data: { updatedAt: new Date() } });
        io.to(`conversation:${conversationId}`).emit('message:new', msg);
        const parts = await prisma.participant.findMany({ where: { conversationId } });
        parts
          .filter((p) => p.userId !== uid)
          .forEach((p) => io.to(`user:${p.userId}`).emit('unread:update', { conversationId }));
        if (ack) ack(msg);
      } catch (e: any) {
        if (ack) ack({ error: e.message });
      }
    });

    socket.on('message:read', async ({ conversationId, lastReadMessageId }: { conversationId: number; lastReadMessageId: number }) => {
      await prisma.participant.updateMany({
        where: { conversationId, userId: uid },
        data: { lastReadMessageId, lastReadAt: new Date() },
      });
      socket.to(`conversation:${conversationId}`).emit('message:read:update', { conversationId, userId: uid, lastReadMessageId });
    });

    socket.on('disconnect', () => {
      online.get(uid)?.delete(socket.id);
      if (online.get(uid)?.size === 0) {
        online.delete(uid);
        io.emit('presence:update', { userId: uid, online: false });
      }
    });
  });
};
