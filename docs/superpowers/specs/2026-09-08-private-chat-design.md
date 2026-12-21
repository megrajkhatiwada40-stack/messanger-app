# Private Chat — Design

Date: 2026-09-08
Stack: Node.js + Express + Classic Prisma + PostgreSQL (Privatemessage) + Socket.IO + Flutter + Provider

## Goal
Simple real-time 1-to-1 chat: register/login (unique username/email+password), search users, private conversations, real-time messages, conversation list with latest preview, timestamps, unread badge/count, read/seen, online/offline, typing indicator, notifications, persistent history. Clean, scalable for groups later.

## Decisions (from brainstorm)
- Prisma: Classic (`prisma/schema.prisma`, `@prisma/client`) — stable, docs-rich. Drop Prisma Next (`contract.prisma`, `@prisma/orm-postgres`, `prisma.config.ts` Next format, `src/prisma/*`).
- Auth: `bcryptjs` + JWT access-token only (v1). Socket.IO `auth.token` verified in `io.use`.
- Layout: Monorepo `messages/` backend root (`src/`, `prisma/`, `.env`) + `messages/frontend/` (`flutter create frontend`).
- Model: Participant pattern for future groups. Conversation-level read state (`Participant.lastReadMessageId` + `lastReadAt`) for scalable unread/seen.

## Architecture
```
messages/
  src/
    app.ts        — express app, middleware, routes mount
    server.ts     — http.createServer(app) + Socket.IO attach, listen
    routes/       — auth.ts, users.ts, conversations.ts, messages.ts
    middleware/   — auth.ts (JWT), error.ts
    socket/       — index.ts, handlers.ts (presence map, typing, read)
    utils/        — jwt.ts, hash.ts
  prisma/
    schema.prisma
  docs/superpowers/specs/
  frontend/       — Flutter app (Provider)
    lib/
      data/       — models, api_service, socket_service
      domain/     — entities
      presentation/ — screens, widgets, providers (AuthProvider, ChatProvider)
```

REST + Socket.IO share JWT. Flutter Provider subscribes to SocketService streams.

## Data Model (Prisma)
```prisma
model User {
  id        Int      @id @default(autoincrement())
  username  String   @unique
  email     String   @unique
  password  String
  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt
  participants Participant[]
  messages     Message[]
}

model Conversation {
  id        Int      @id @default(autoincrement())
  isGroup   Boolean  @default(false)
  name      String?
  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt
  participants Participant[]
  messages     Message[]
}

model Participant {
  id                Int      @id @default(autoincrement())
  userId            Int
  conversationId    Int
  lastReadMessageId Int?
  lastReadAt        DateTime?
  joinedAt          DateTime @default(now())
  user              User         @relation(fields: [userId], references: [id], onDelete: Cascade)
  conversation      Conversation @relation(fields: [conversationId], references: [id], onDelete: Cascade)
  @@unique([userId, conversationId])
  @@index([conversationId])
}

model Message {
  id             Int      @id @default(autoincrement())
  conversationId Int
  senderId       Int
  content        String
  createdAt      DateTime @default(now())
  sender         User         @relation(fields: [senderId], references: [id], onDelete: Cascade)
  conversation   Conversation @relation(fields: [conversationId], references: [id], onDelete: Cascade)
  @@index([conversationId, createdAt])
}
```
Enforce 1-1: service finds existing conversation where participants are exactly [a,b] (both present, count 2, not group). Optionally DB helper: sorted pair lookup.

## API
- POST /api/auth/register {username,email,password} → 201 + {user,token}
- POST /api/auth/login {emailOrUsername,password} → {user,token}
- GET /api/users/search?q= (auth, ilike username/email, exclude self, limit 20)
- GET /api/conversations (auth, for user) → with participants.user, messages[0] latest, unreadCount computed
- POST /api/conversations {participantId | username} → find-or-create 1-1, returns conversation
- GET /api/conversations/:id/messages?limit=&cursor= (pagination)
- PATCH /api/conversations/:id/read {lastReadMessageId} → update Participant

## Socket.IO
Auth: `io = new Server(httpServer, {cors:{origin:"*"}}); io.use(jwtVerify)`.
In-memory: `onlineUsers = Map<userId, Set<socketId>>`.
Rooms: `user:{id}`, `conversation:{id}` on join.
Events:
- client → `join_conversation`, `leave_conversation`, `send_message {conversationId,content}`, `typing:start|stop {conversationId}`, `message:read {conversationId,lastReadMessageId}`
- server → `message:new {message}`, `typing:update {userId,isTyping}`, `presence:update {userId,online}`, `message:read:update {userId,lastReadMessageId}`, `unread:update {conversationId,unreadCount}`
On `send_message`: create Message, update Conversation.updatedAt, emit to `conversation:{id}`, emit `unread:update` to other participants.

## Flutter (Provider, clean lite)
- `ApiService` (dio/http + token storage flutter_secure_storage)
- `SocketService` (socket_io_client, connect with token, streams)
- `AuthProvider` (register/login/logout, token, user)
- `ChatProvider` (conversations, messages, search results, typing, presence, unread)
- Screens: Login, Register, ConversationList (latest preview + timestamp + unread badge + online dot), SearchUsers, Chat (bubbles + timestamp + seen check, typing indicator, app-bar presence)
- Notifications: foreground via Provider badge, background via flutter_local_notifications on `message:new` when not in chat.

## Error Handling
REST: 400 validation (zod), 401 JWT, 404, 500. Socket: `error` event with `{message}`.
Flutter: SnackBar + retry, socket auto-reconnect.

## Testing
- Backend: supertest for auth, search, conversation find-or-create; socket test with two clients exchanging message.
- Frontend: ChatProvider unit test.
- Verify: `psql Privatemessage \dt`, `npx prisma db push`, `curl` auth flow, two flutter emulators messaging.

## Non-goals v1
No group ops, no file upload, no Redis, no refresh tokens, no E2E encryption, no pagination infinite scroll beyond cursor.

## Next Step
Writing-plans → phased implementation: 1) classic Prisma switch, 2) auth, 3) users search, 4) conversations+messages, 5) Socket.IO, 6) Flutter scaffold + providers + screens.
