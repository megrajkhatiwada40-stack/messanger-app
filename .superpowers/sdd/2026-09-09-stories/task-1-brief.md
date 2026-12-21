### Task 1: Prisma models + push

**Files:**
- Modify: `prisma/schema.prisma`

**Interfaces:**
- Produces: `Story` and `StoryView` models (field `expiresAt DateTime`, relation back to `User`), `User.stories` / `User.storyViews`.

- [ ] **Step 1: Add models**

Edit `prisma/schema.prisma`. Add to the end of the `User` model block (after `messages`):

```prisma
  stories    Story[]
  storyViews StoryView[]
```

Then append two new models:

```prisma
model Story {
  id        Int        @id @default(autoincrement())
  userId    Int
  content   String
  createdAt DateTime   @default(now())
  expiresAt DateTime
  user      User       @relation(fields: [userId], references: [id], onDelete: Cascade)
  views     StoryView[]

  @@index([userId, expiresAt])
}

model StoryView {
  id       Int      @id @default(autoincrement())
  storyId  Int
  userId   Int
  viewedAt DateTime @default(now())
  story    Story    @relation(fields: [storyId], references: [id], onDelete: Cascade)
  user     User     @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@unique([storyId, userId])
  @@index([storyId])
}
```

- [ ] **Step 2: Push schema + generate client**

Run: `npx prisma db push`
Expected: confirms `Story` and `StoryView` created. Then `npx prisma generate`.

- [ ] **Step 3: Typecheck**

Run: `npx tsc --noEmit`
Expected: no output (clean).

---

