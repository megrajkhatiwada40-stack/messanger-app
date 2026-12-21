import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import authRoutes from './routes/auth.js';
import usersRoutes from './routes/users.js';
import conversationsRoutes from './routes/conversations.js';
import storiesRoutes from './routes/stories.js';
import { errorHandler } from './middleware/error.js';

export const app = express();
app.use(cors());
app.use(express.json());
app.use('/uploads', express.static('uploads'));

app.get('/', (_req, res) => res.json({ status: 'ok', db: 'Privatemessage', message: 'Chat API running' }));
app.get('/health', (_req, res) => res.json({ status: 'ok' }));

app.use('/api/auth', authRoutes);
app.use('/api/users', usersRoutes);
app.use('/api/conversations', conversationsRoutes);
app.use('/api/stories', storiesRoutes);

app.use(errorHandler);
