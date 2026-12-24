"use client";

import { createScope, createTimeline, onScroll, stagger } from "animejs";
import { useEffect, useRef } from "react";
import { wally } from "@/wally/bus";
import { STILL } from "@/lib/motion";
import { WallyFlat } from "@/wally/wally-flat";

/** The verified MTN MoMo transfer layout, with an invented payment in it. `keep` marks what lands in the ledger. */
const MESSAGE: { text: string; keep?: "amount" | "name" | "note" }[] = [
  ..."Payment made for GHS".split(" ").map((text) => ({ text })),
  { text: "35.00", keep: "amount" },
  { text: "to" },
  { text: "AUNTIE ESI.", keep: "name" },
  ..."Current Balance: GHS 412.60. Available Balance: GHS 412.60. Reference:".split(" ").map((text) => ({ text })),
  { text: "waakye.", keep: "note" },
  ..."Transaction ID: 90000000001. Fee charged: GHS 0.00 TAX charged: GHS 0.00.".split(" ").map((text) => ({ text })),
];

const ROWS = [
  { name: "MTN BUNDLE", detail: "Airtime & Data", amount: "−GH₵10.00" },
  { name: "KOJO ANTWI", detail: "Cash Withdrawn", amount: "−GH₵200.00" },
  { name: "AMA MENSAH", detail: "Money in", amount: "+GH₵150.00" },
];

const READ_UNTIL = 0.36;

export function ReadScene() {
  const root = useRef<HTMLElement>(null);

  useEffect(() => {
    const section = root.current;
    if (!section) return;

    const build = () =>
      createScope({ root: section, mediaQueries: { still: STILL } }).add((self) => {
        if (self?.matches.still) return;
        const words = [...section.querySelectorAll<HTMLElement>("[data-word]")];
        const kept = words.filter((w) => w.dataset.keep);
        const flights = kept.map((word) => {
          const slot = section.querySelector<HTMLElement>(`[data-slot="${word.dataset.keep}"]`);
          const a = word.getBoundingClientRect();
          const b = slot?.getBoundingClientRect() ?? a;
          return {
            word,
            x: b.left - a.left,
            y: b.top - a.top,
            scale: slot ? parseFloat(getComputedStyle(slot).fontSize) / parseFloat(getComputedStyle(word).fontSize) : 1,
          };
        });

        const tl = createTimeline({
          defaults: { ease: "linear" },
          autoplay: onScroll({ target: section, enter: "top top", leave: "bottom bottom", sync: true }),
        });

        tl.add(words, { opacity: [0.32, 1], duration: 12, delay: stagger(330 / words.length) }, 10)
          .add(words.filter((w) => !w.dataset.keep), { opacity: 0, duration: 40, delay: stagger(3, { from: "random" }) }, 385)
          .add("[data-bubble]", { opacity: 0, duration: 90 }, 440)
          .add("[data-before]", { opacity: 0, y: "-1.5rem", duration: 60 }, 400)
          .add("[data-after]", { opacity: [0, 1], y: ["1.5rem", 0], duration: 70 }, 480);

        flights.forEach(({ word, x, y, scale }, i) => {
          tl.add(word, { x, y, scale, duration: 130, ease: "inOut(3)" }, 450 + i * 22).add(word, { opacity: 0, duration: 6 }, 630);
        });

        tl.add("[data-first] [data-slot]", { opacity: [0, 1], duration: 6 }, 626)
          .add("[data-first] [data-extra]", { opacity: [0, 1], duration: 40 }, 640)
          .add("[data-row]", { opacity: [0, 1], y: ["2.5rem", 0], duration: 60, delay: stagger(45), ease: "out(3)" }, 680)
          .add("[data-coda]", { opacity: [0, 1], duration: 50 }, 860)
          .add({ duration: 40 }, 960);
      });

    let scope = build();
    let width = window.innerWidth;
    let timer = 0;
    const rebuild = () => {
      window.clearTimeout(timer);
      timer = window.setTimeout(() => {
        if (window.innerWidth === width) return;
        width = window.innerWidth;
        scope.revert();
        scope = build();
      }, 150);
    };
    window.addEventListener("resize", rebuild);
    let alive = true;
    document.fonts.ready.then(() => {
      if (!alive) return;
      scope.revert();
      scope = build();
    });

    // His eyes follow the words as they light up, then drop to the ledger.
    const words = section.querySelectorAll<HTMLElement>("[data-word]");
    const ledger = section.querySelector<HTMLElement>("[data-ledger]");
    wally.setGaze("read", () => {
      const s = section.getBoundingClientRect();
      const p = -s.top / Math.max(s.height - window.innerHeight, 1);
      const el = p < READ_UNTIL + 0.05 ? words[Math.min(Math.max(Math.floor((p / READ_UNTIL) * words.length), 0), words.length - 1)] : ledger;
      if (!el) return null;
      const r = el.getBoundingClientRect();
      return { x: r.left + r.width / 2, y: r.top + r.height / 2 };
    });

    return () => {
      alive = false;
      window.clearTimeout(timer);
      window.removeEventListener("resize", rebuild);
      wally.setGaze("read", null);
      scope.revert();
    };
  }, []);

  return (
    <section ref={root} data-scene="read" className="scene-read relative bg-white text-ink">
      <div className="scene-stick above-wally">
        <div data-wally className="wally-spot spot-read">
          <WallyFlat className="wally-flat" />
        </div>
        <div className="panel-stack">
          <div className="grid content-start gap-6 md:gap-8">
            <h2 data-before className="display text-[clamp(1.8rem,4.6vw,4.25rem)] text-balance">
              Every MoMo payment sends you one of these.
            </h2>
            <div className="relative max-w-[44rem] p-6 md:p-9">
              <div data-bubble className="absolute inset-0 rounded-[2rem] rounded-bl-md bg-mist" />
              <p className="relative text-[clamp(1.0625rem,1.9vw,1.6rem)] leading-[1.5] font-semibold">
                {MESSAGE.map((word, i) => (
                  <span key={i}>
                    <span data-word data-keep={word.keep} className={`inline-block origin-top-left ${word.keep ? "font-bold" : ""}`}>
                      {word.text}
                    </span>{" "}
                  </span>
                ))}
              </p>
            </div>
          </div>

          <div className="panel-after grid content-start gap-6 md:gap-8">
            <h2 data-after className="display text-[clamp(1.8rem,4.6vw,4.25rem)] text-balance">
              Wally reads it and writes this down.
            </h2>
            <ul data-ledger className="max-w-[44rem] !opacity-100">
              <li data-first className="grid grid-cols-[1fr_auto] items-baseline gap-x-4 border-b-2 border-mist py-2.5 md:py-4">
                <span data-slot="name" className="text-lg font-bold md:text-2xl">AUNTIE ESI</span>
                <span className="text-lg font-bold whitespace-nowrap tabular-nums md:text-2xl">
                  <span data-extra>−GH₵</span>
                  <span data-slot="amount">35.00</span>
                </span>
                <span className="text-muted">
                  <span data-slot="note" className="font-semibold">waakye</span>
                  <span data-extra>, Food &amp; Market</span>
                </span>
              </li>
              {ROWS.map((row) => (
                <li key={row.name} data-row className="grid grid-cols-[1fr_auto] items-baseline gap-x-4 border-b-2 border-mist py-2.5 last:border-0 md:py-4">
                  <span className="text-lg font-bold md:text-2xl">{row.name}</span>
                  <span className="text-lg font-bold whitespace-nowrap tabular-nums md:text-2xl">{row.amount}</span>
                  <span className="text-muted">{row.detail}</span>
                </li>
              ))}
            </ul>
            <p data-coda className="max-w-[34rem] text-[1.0625rem] text-muted max-md:-mt-3 max-md:text-base [@media(max-height:700px)]:hidden">
              He starts with the messages already on your phone, so your history is there on the first day.
            </p>
          </div>
        </div>
      </div>
    </section>
  );
}
