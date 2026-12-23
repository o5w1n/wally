"use client";

import Link from "next/link";
import { useActionState, useEffect, useRef, useState } from "react";
import { join, type JoinState } from "@/app/actions";
import { wally } from "@/wally/bus";
import { WallyFlat } from "@/wally/wally-flat";
import { SiteLinks } from "./site-links";

const START: JoinState = { status: "idle" };

export function JoinScene() {
  const [state, action, pending] = useActionState(join, START);
  const [email, setEmail] = useState("");
  const [typing, setTyping] = useState(false);
  const input = useRef<HTMLInputElement>(null);
  const done = useRef<HTMLHeadingElement>(null);

  const joined = state.status === "joined";
  const failed = state.status === "error";
  const badEmail = failed && state.field;

  useEffect(() => {
    wally.setMood("join", joined ? "celebrating" : typing ? (badEmail ? "peeking" : "hiding") : "content");
  }, [joined, typing, badEmail]);

  useEffect(() => {
    if (state.status === "joined") {
      done.current?.focus({ preventScroll: true });
      wally.hop(0.16);
      const second = window.setTimeout(() => wally.hop(0.08), 520);
      return () => window.clearTimeout(second);
    }
    if (state.status === "error" && state.field) input.current?.focus();
  }, [state]);

  return (
    <section id="join" data-scene="join" className="relative overflow-clip bg-mint text-night">
      <div className="relative min-[900px]:min-h-[86svh]">
        <div data-wally className="wally-spot spot-join">
          <WallyFlat className="wally-flat" />
        </div>
        <div className="above-wally flex flex-col justify-center px-5 pt-[calc(28svh+7rem)] pb-16 min-[900px]:min-h-[86svh] min-[900px]:w-[58%] min-[900px]:px-10 min-[900px]:py-20">
          {state.status === "joined" ? (
            <div>
              <h2 ref={done} tabIndex={-1} className="display text-[clamp(2.75rem,7.4vw,7.25rem)] outline-none shadow-none">
                You&rsquo;re on the list.
              </h2>
              <p className="mt-6 max-w-[32rem] text-xl font-semibold [overflow-wrap:anywhere]">
                We&rsquo;ll write to {state.email} when Wally is ready to install.
              </p>
              <div className="mt-8 grid max-w-[32rem] grid-cols-[1fr_auto] gap-x-4 rounded-3xl bg-white px-6 py-5">
                <span className="text-lg font-bold">WALLY WAITLIST</span>
                <span className="text-lg font-bold tabular-nums">GH₵0.00</span>
                <span className="text-muted">One place, saved</span>
                <span className="text-right text-muted tabular-nums">Fee GH₵0.00</span>
              </div>
            </div>
          ) : (
            <>
              <h2 className="display text-[clamp(2.75rem,7.4vw,7.25rem)] text-balance">Want him on your phone?</h2>
              <form action={action} noValidate className="mt-8 max-w-[34rem]">
                <label htmlFor="email" className="text-lg font-bold">
                  Your email
                </label>
                <p id="email-hint" className="font-medium text-pretty">
                  Use the one on your Google Play account, so an early invite can reach you.
                </p>
                <div className="mt-3 flex rounded-full bg-white p-1.5 focus-within:outline-3 focus-within:outline-offset-4 focus-within:outline-night max-sm:flex-col max-sm:gap-1.5 max-sm:rounded-[2rem]">
                  <input
                    ref={input}
                    id="email"
                    name="email"
                    type="email"
                    inputMode="email"
                    autoComplete="email"
                    maxLength={254}
                    placeholder="ama@gmail.com"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    aria-invalid={badEmail}
                    aria-describedby={failed ? "email-error email-hint" : "email-hint"}
                    onFocus={() => setTyping(true)}
                    onBlur={() => setTyping(false)}
                    className="min-h-14 min-w-0 flex-1 bg-transparent px-5 text-lg font-semibold outline-none shadow-none placeholder:text-night/60"
                  />
                  <button
                    disabled={pending}
                    className="min-h-14 rounded-full bg-night px-7 text-lg font-bold text-white transition-transform active:scale-95 disabled:opacity-70"
                  >
                    {pending ? "Joining…" : "Join the waitlist"}
                  </button>
                </div>
                <div className="absolute -left-[9999px]" aria-hidden="true">
                  <label htmlFor="website">Leave this empty</label>
                  <input id="website" name="website" tabIndex={-1} autoComplete="off" />
                </div>
                <p className="mt-3 font-medium">
                  We only use it for Wally. Read the{" "}
                  <Link href="/privacy" className="font-bold underline underline-offset-4">
                    privacy policy
                  </Link>
                  .
                </p>
                <p id="email-error" role="alert" className="mt-3 min-h-[3em] font-bold text-[#7a1020]">
                  {failed ? state.message : ""}
                </p>
              </form>
            </>
          )}
        </div>
      </div>

      <footer className="above-wally grid gap-x-10 gap-y-6 bg-night px-5 py-12 text-blush min-[900px]:grid-cols-3 min-[900px]:px-10">
        <p>
          <strong className="block font-bold text-white">What you&rsquo;ll need</strong>
          An Android 8 phone or newer, and MTN MoMo. You can type in cash spending yourself.
        </p>
        <p>
          <strong className="block font-bold text-white">What this website keeps</strong>
          Your email, so we can invite you, and for a short time a scrambled copy of your internet address, to stop spam.
          The app keeps everything on your phone.
        </p>
        <p>
          <strong className="block font-bold text-white">Not an MTN product</strong>
          Wally is independent and isn&rsquo;t affiliated with MTN.
        </p>
        <div className="min-[900px]:col-span-3">
          <SiteLinks />
        </div>
      </footer>
    </section>
  );
}
