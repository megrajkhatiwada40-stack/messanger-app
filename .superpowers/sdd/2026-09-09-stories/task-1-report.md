# Task 1: Prisma models + push

## What You Changed

Modified `prisma/schema.prisma`:
- Added `stories Story[]` and `storyViews StoryView[]` to the `User` model
- Added the `Story` model with fields: `id`, `userId`, `content`, `createdAt`, `expiresAt`, `user` (relation), `views` (relation), and index on `[userId, expiresAt]`
- Added the `StoryView` model with fields: `id`, `storyId`, `userId`, `viewedAt`, `story` (relation), `user` (relation), unique constraint on `[storyId, userId]`, and index on `[storyId]`

## Output of `prisma db push`

```
Environment variables loaded from .env
Prisma schema loaded from prisma/schema.prisma
Datasource "db": PostgreSQL database "Privatemessage", schema "public" at "localhost:5432"

🚀  Your database is now in sync with your Prisma schema. Done in 85ms

Running generate... (Use --skip-generate to skip the generators)
✔ Generated Prisma Client (v6.19.3) to ./node_modules/@prisma/client in 42ms
```

Tables created: `Story` and `StoryView` in the PostgreSQL database.

## Output of `npx tsc --noEmit`

No output (clean).

## Files Changed

- `prisma/schema.prisma`

## Issues or Concerns

None. The schema was modified exactly per the brief, both Prisma commands succeeded, and the TypeScript check is clean.
