import { createServer } from 'http';
import { Server } from 'socket.io';
import { app } from './app.js';
import { setupSocket } from './socket/index.js';

const httpServer = createServer(app);
const io = new Server(httpServer, { cors: { origin: '*' } });
setupSocket(io);

const PORT = Number(process.env.PORT) || 3000;
httpServer.listen(PORT, () => console.log(`Server running on http://localhost:${PORT}`));
