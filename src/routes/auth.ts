import { Router } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma.js';
import { hashPassword, comparePassword } from '../utils/hash.js';
import { signToken, verifyToken } from '../lib/jwt.js';
import { authMiddleware } from '../middleware/auth.js';

const r = Router();
const regSchema = z.object({
  username: z.string().min(3).max(20).regex(/^[a-zA-Z0-9_]+$/, 'Only alphanumeric and underscore'),
  email: z.string().email(),
  password: z.string().min(6),
});

r.post('/register', async (req, res, next) => {
  try {
    const p = regSchema.parse(req.body);
    const exists = await prisma.user.findFirst({
      where: { OR: [{ email: p.email }, { username: p.username }] },
    });
    if (exists) return res.status(409).json({ error: 'Username or email already taken' });
    const user = await prisma.user.create({
      data: { username: p.username, email: p.email, password: await hashPassword(p.password) },
    });
    const token = signToken(user.id);
    res.status(201).json({ user: { id: user.id, username: user.username, email: user.email }, token });
  } catch (e) {
    next(e);
  }
});

r.post('/login', async (req, res, next) => {
  try {
    const { emailOrUsername, password } = z
      .object({ emailOrUsername: z.string(), password: z.string() })
      .parse(req.body);
    const user = await prisma.user.findFirst({
      where: { OR: [{ email: emailOrUsername }, { username: emailOrUsername }] },
    });
    if (!user || !(await comparePassword(password, user.password)))
      return res.status(401).json({ error: 'Invalid credentials' });
    const token = signToken(user.id);
    res.json({ user: { id: user.id, username: user.username, email: user.email }, token });
  } catch (e) {
    next(e);
  }
});

r.get('/me', authMiddleware, async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const user = await prisma.user.findUnique({ where: { id: uid }, select: { id: true, username: true, email: true } });
    if (!user) return res.status(404).json({ error: 'User not found' });
    res.json(user);
  } catch (e) {
    next(e);
  }
});

r.patch('/me', authMiddleware, async (req, res, next) => {
  try {
    const uid = (req as any).userId as number;
    const body = z
      .object({
        username: z.string().min(3).max(20).regex(/^[a-zA-Z0-9_]+$/, 'Only alphanumeric and underscore').optional(),
        email: z.string().email().optional(),
        currentPassword: z.string().optional(),
        newPassword: z.string().min(6).optional(),
      })
      .refine((d) => !d.newPassword || d.currentPassword, { message: 'currentPassword is required' })
      .parse(req.body);

    const data: Record<string, string> = {};
    if (body.username) data.username = body.username;
    if (body.email) data.email = body.email;
    if (body.newPassword) data.password = await hashPassword(body.newPassword);

    if (Object.keys(data).length === 0) return res.status(400).json({ error: 'Nothing to update' });

    if (body.newPassword) {
      const cur = await prisma.user.findUnique({ where: { id: uid }, select: { password: true } });
      if (!cur || !(await comparePassword(body.currentPassword!, cur.password)))
        return res.status(401).json({ error: 'Current password is incorrect' });
    }

    if (body.username || body.email) {
      const conflict = await prisma.user.findFirst({
        where: { id: { not: uid }, OR: [{ email: body.email ?? '' }, { username: body.username ?? '' }] },
      });
      if (conflict) return res.status(409).json({ error: 'Username or email already taken' });
    }

    const user = await prisma.user.update({ where: { id: uid }, data, select: { id: true, username: true, email: true } });
    res.json(user);
  } catch (e) {
    next(e);
  }
});

export default r;
