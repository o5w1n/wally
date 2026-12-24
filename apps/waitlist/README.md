# Wally waitlist

The waitlist website for Wally. Next.js, Tailwind, Anime.js for scroll timelines, and a small hand-written WebGL2 Wally in `src/wally`. His shape and poses are ported from `apps/mobile/lib/ui/shared/wally_mascot.dart`.

## Run it

```
npm install
npm run dev
```

Without the settings below the page works, but the form says it can't save the email.

## Turn sign-ups on

1. Create an API key at resend.com with **Full access**. A "Sending access" key can't add people to the list.
2. Copy `.env.example` to `.env` and put the key in it. Set the same value in the hosting project.

Sign-ups appear under Contacts in Resend. To email them you first have to verify a domain there.

The name and email on `/privacy` are in `src/lib/contact.ts`. If the app or the waitlist changes what it stores, update `src/app/privacy/page.tsx` and its date.

Host it somewhere that sets `x-forwarded-for` itself, as Vercel does. The sign-up limit counts by that address. It's kept in memory, so on a host that runs several copies of the site each copy counts separately.
