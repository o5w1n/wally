import type { Metadata } from "next";
import Link from "next/link";
import { Logo } from "@/components/logo";
import { SiteLinks } from "@/components/site-links";
import { CONTACT } from "@/lib/contact";
import { WallyFlat } from "@/wally/wally-flat";

const description =
  "What the Wally app reads on your phone, what this website keeps when you join the waitlist, and how to have it removed.";

export const metadata: Metadata = {
  title: "Privacy policy | Wally",
  description,
  openGraph: { title: "Wally privacy policy", description, type: "website", siteName: "Wally" },
};

const UPDATED = "23 December 2026";

const CONTENTS = [
  ["website", "This website"],
  ["remove", "Remove your email"],
  ["app", "The Wally app"],
  ["sharing", "When app data leaves your phone"],
  ["deleting", "Deleting app data"],
  ["rights", "Your rights"],
  ["contact", "Contact"],
] as const;

const LINK = "font-semibold text-green underline underline-offset-4";

function Section({ id, title, children }: { id: string; title: string; children: React.ReactNode }) {
  return (
    <section id={id} className="scroll-mt-8 space-y-4">
      <h2 className="display text-3xl text-balance md:text-4xl">{title}</h2>
      {children}
    </section>
  );
}

function Item({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <div>
      <h3 className="font-bold">{title}</h3>
      <p>{children}</p>
    </div>
  );
}

export default function Privacy() {
  const mail = (
    <a href={`mailto:${CONTACT.email}`} className={`${LINK} [overflow-wrap:anywhere]`}>
      {CONTACT.email}
    </a>
  );

  return (
    <div className="bg-white text-night">
      <header className="relative overflow-clip bg-green px-5 pt-5 pb-14 text-blush md:px-10 md:pt-7 md:pb-20">
        <div className="flex items-center justify-between gap-6">
          <Link href="/" className="rounded-lg">
            <Logo className="h-14 w-auto md:h-16" />
          </Link>
          <Link
            href="/#join"
            className="inline-flex min-h-11 items-center rounded-full bg-blush px-5 font-bold text-night transition-transform active:scale-95"
          >
            Join the waitlist
          </Link>
        </div>
        <h1 className="display mt-14 text-[clamp(2.75rem,8vw,7rem)] md:mt-20">Privacy policy</h1>
        <p className="mt-6 max-w-[34rem] text-xl font-semibold text-pretty">
          The app keeps your money records on your phone. This website keeps your email, and only if you join the
          waitlist.
        </p>
        <p className="mt-4">Last updated {UPDATED}</p>
        <div className="absolute right-[6%] -bottom-16 w-[21rem] max-[1099px]:hidden">
          <WallyFlat />
        </div>
      </header>

      <div className="grid gap-12 px-5 py-14 md:px-10 md:py-20 min-[900px]:grid-cols-[18rem_minmax(0,1fr)] min-[900px]:gap-16">
        <nav aria-label="On this page" className="min-[900px]:sticky min-[900px]:top-10 min-[900px]:self-start">
          <ul>
            {CONTENTS.map(([id, label]) => (
              <li key={id}>
                <a href={`#${id}`} className={`${LINK} inline-flex min-h-11 items-center`}>
                  {label}
                </a>
              </li>
            ))}
          </ul>
        </nav>

        <main className="max-w-[40rem] space-y-16 text-[1.0625rem] leading-relaxed">
          <Section id="website" title="This website">
            <Item title="Your email">
              If you join the waitlist, we store your email and the date you joined. We use it to tell you when Wally is
              ready and to invite you to try it early. We don&rsquo;t sell it or use it for anything else.
            </Item>
            <Item title="Your internet address">
              To stop spam, we count how many sign-ups come from the same internet address in an hour. We store a
              scrambled code in place of the address. Once a code is an hour old, the next sign-up from anyone deletes
              it.
            </Item>
            <Item title="Cookies and tracking">
              This website sets no cookies. It has no ads and no analytics.
            </Item>
            <Item title="Companies that help us run it">
              Supabase stores the waitlist for us. The company that hosts this website can see the internet address and
              browser of each visitor, as any web host can. Their computers may be outside Ghana.
            </Item>
            <Item title="How long we keep your email">
              Until we&rsquo;ve told you Wally is ready, or until you ask us to remove it.
            </Item>
          </Section>

          <Section id="remove" title="Remove your email">
            <p>
              Write to {mail} from the email you joined with and ask us to remove it. You don&rsquo;t need to say why.
            </p>
          </Section>

          <Section id="app" title="The Wally app">
            <Item title="What it reads">
              If you allow it, Wally reads text messages from one sender: MobileMoney, the name MTN MoMo uses. It
              doesn&rsquo;t read messages from anyone else. You can say no and type your spending in yourself.
            </Item>
            <Item title="What it keeps on your phone">
              Your transactions: the amount, fee, balance, date, reference and the other person&rsquo;s name or number.
              It also keeps copies of the MoMo messages they came from, and anything you add, such as notes, categories
              and your budget. It skips messages it recognises as one-time codes or promotions.
            </Item>
            <Item title="What it sends us">
              Nothing. The app is built without internet access, so it has no way to send your records to us. It has no
              account, ads or analytics.
            </Item>
            <Item title="What else it asks for">
              Notifications, if you want a reminder to sort new spending. You can also lock the app with your
              fingerprint, face or phone PIN. Android does the checking, and Wally never sees them.
            </Item>
            <Item title="Who it&rsquo;s for">
              Wally is made for adults who use MTN MoMo in Ghana. It isn&rsquo;t meant for anyone under 18.
            </Item>
          </Section>

          <Section id="sharing" title="When app data leaves your phone">
            <Item title="When you export">
              You can export your records as a file and choose where it goes. After that, the app or person you send it
              to has a copy.
            </Item>
            <Item title="When you share a message Wally couldn&rsquo;t read">
              Wally hides names and numbers first and shows you the result. Check it before you share it. We use these
              samples only to teach Wally new message formats.
            </Item>
            <Item title="When you change phones">
              Wally&rsquo;s records are left out of Android&rsquo;s cloud backup. Some tools that copy one phone
              straight to another may still copy them to your new phone.
            </Item>
          </Section>

          <Section id="deleting" title="Deleting app data">
            <p>
              Deleting one transaction takes it out of your records but doesn&rsquo;t erase the message it came from. To
              erase everything Wally has stored, open Settings and choose Delete all data, or uninstall the app. Your
              text messages stay in your phone&rsquo;s inbox. Files you exported and saved elsewhere stay there too.
            </p>
          </Section>

          <Section id="rights" title="Your rights">
            <p>
              Ghana&rsquo;s Data Protection Act, 2012 (Act 843) lets you ask what we hold about you, have it corrected
              or removed, and tell us to stop using it. For the waitlist, write to us. For the app, your records are on
              your phone, so you can see, change, export and delete them there.
            </p>
            <p>
              If you think we&rsquo;ve handled your information badly, you can complain to the{" "}
              <a href="https://dpc.gov.gh" className={LINK}>
                Data Protection Commission
              </a>
              .
            </p>
            <p>If this policy changes, we&rsquo;ll update this page and the date at the top.</p>
          </Section>

          <Section id="contact" title="Contact">
            <p>
              {CONTACT.name} makes Wally and is responsible for the information described here. Write to {mail}.
            </p>
          </Section>
        </main>
      </div>

      <footer className="bg-night px-5 py-10 text-blush md:px-10">
        <SiteLinks />
      </footer>
    </div>
  );
}
