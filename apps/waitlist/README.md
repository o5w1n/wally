# Wally waitlist

The waitlist website for Wally. Next.js, Tailwind, Anime.js for scroll timelines, and a small hand-written WebGL2 Wally in `src/wally`. His shape and poses are ported from `apps/mobile/lib/ui/shared/wally_mascot.dart`.

## Run it

```
npm install
npm run dev
```

Without the settings below the page works, but the form says it can't save the email.

## Turn sign-ups on

1. Create a Supabase project and run `supabase/migrations/20261223120000_waitlist.sql` in its SQL editor.
2. Copy `.env.example` to `.env.local` and fill it in. Set the same three values in the hosting project.

The name and email on `/privacy` are in `src/lib/contact.ts`. If the app or the sign-up table changes what it stores, update `src/app/privacy/page.tsx` and its date.

Sign-ups land in the `waitlist` table. The website can add to it and can't read it.

Host it somewhere that sets `x-forwarded-for` itself, as Vercel does. The sign-up limit counts by that address.
