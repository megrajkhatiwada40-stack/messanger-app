import { Router } from 'express';
import { prisma } from '../lib/prisma.js';
import { authMiddleware } from '../middleware/auth.js';

const r = Router();
r.use(authMiddleware);

r.get('/search', async (req, res, next) => {
  try {
    const q = String(req.query.q || '').trim();
    if (!q) return res.json([]);
    const userId = (req as any).userId as number;
    const users = await prisma.user.findMany({
      where: {
        AND: [
          { id: { not: userId } },
          { OR: [{ username: { contains: q, mode: 'insensitive' } }, { email: { contains: q, mode: 'insensitive' } }] },
        ],
      },
      take: 20,
      select: { id: true, username: true, email: true, createdAt: true },
    });
    res.json(users);
  } catch (e) {
    next(e);
  }
});

export default r;
