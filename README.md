# Messenger App

A real-time messaging app with a Node.js/Express backend and a Flutter frontend.

## Features

- User registration and login (JWT authentication)
- Private and group conversations
- Real-time messaging via Socket.IO
- Instagram-style stories with image/video uploads and view tracking
- User search and profiles

## Tech Stack

- **Backend:** Node.js, Express, TypeScript, Prisma, PostgreSQL, Socket.IO
- **Frontend:** Flutter (Dart) with Provider and Dio

## Project Structure

```
src/                 Express API (routes, middleware, socket handlers)
prisma/              Prisma schema
frontend/            Flutter app
uploads/             Uploaded story media (git-ignored)
docs/                Design docs and plans
```

## Getting Started

### Prerequisites

- Node.js 20+
- PostgreSQL 15+
- Flutter SDK

### Backend Setup

1. Install dependencies:

   ```bash
   npm install
   ```

2. Configure environment variables:

   ```bash
   cp .env.example .env
   ```

   Set `DATABASE_URL` to your PostgreSQL connection string and `JWT_SECRET` to a secure secret.

3. Push the Prisma schema and generate the client:

   ```bash
   npm run db:push
   npm run db:generate
   ```

4. Start the server:

   ```bash
   npm run dev
   ```

   The API runs at `http://localhost:3000`.

### Frontend Setup

```bash
cd frontend
flutter pub get
flutter run
```

The Flutter app expects the API at `http://localhost:3000` (use `10.0.2.2:3000` on an Android emulator, or pass `--dart-define=API_URL=<url>`).

## API

- `POST /api/auth/register`, `POST /api/auth/login`
- `/api/users` — user search and profiles
- `/api/conversations` — conversations and messages
- `/api/stories` — stories and views
- Socket.IO for real-time message delivery
