"use client";

import { useEffect, useState, type FormEvent } from "react";
import { formatCedis } from "@/lib/money";
import { parseQuickLog } from "@/lib/quick-log";
import { wally } from "@/wally/bus";
import { WallyFlat } from "@/wally/wally-flat";

const LEFT_AT_START = 56_000;
const DAYS_LEFT = 14;
const EXAMPLES = ["35 waakye", "12 trotro", "50 prepaid", "400 rent"];

export function DayScene() {
  const [left, setLeft] = useState(LEFT_AT_START);
  const [text, setText] = useState("");
  const [hidden, setHidden] = useState(false);
  const [note, setNote] = useState("Type a spend the way you'd say it, or tap one.");

  const over = left < 0;
  // The app's own sum: what's left of the budget, shared over the days to go.
  const safe = over ? 0 : Math.floor(left / DAYS_LEFT);
  const show = (pesewas: number) => (hidden ? "GH₵ ••••" : formatCedis(pesewas));

  useEffect(() => {
    wally.setMood("day", hidden ? "hiding" : over ? "concerned" : "content");
  }, [hidden, over]);

  function log(entry: string) {
    const parsed = parseQuickLog(entry);
    if (!parsed) {
      setNote("Add an amount first, like 35 waakye.");
      return;
    }
    setText("");
    if (parsed.inflow) {
      setNote(`${formatCedis(parsed.pesewas)} logged as money in. Your budget stays the same.`);
      wally.hop();
      return;
    }
    setLeft((v) => v - parsed.pesewas);
    setNote(
      parsed.category
        ? `${formatCedis(parsed.pesewas)} logged under ${parsed.category}.`
        : `${formatCedis(parsed.pesewas)} logged under Food & Market. In the app you can pick another category.`,
    );
    wally.hop();
  }

  function submit(event: FormEvent) {
    event.preventDefault();
    log(text);
  }

  return (
    <section data-scene="day" className="relative overflow-clip bg-orange text-bark">
      <div data-wally className="wally-spot spot-day">
        <WallyFlat className="wally-flat" />
      </div>
      <div className="above-wally flex min-h-svh flex-col justify-center px-5 pt-20 pb-[42svh] min-[900px]:px-10 min-[900px]:py-16">
        <h2 className="display text-[clamp(1.6rem,3vw,2.75rem)]">Safe to spend today</h2>
        <p className="display mt-3 text-[clamp(3.5rem,13vw,13rem)] whitespace-nowrap tabular-nums" aria-live="polite">
          {show(safe)}
        </p>
        <div className="mt-2 flex flex-wrap items-center gap-x-5 gap-y-3">
          <p className="text-lg font-semibold">
            {over ? `Over budget by ${show(-left)}.` : `${show(left)} left in the budget, ${DAYS_LEFT} days to go.`}
          </p>
          <button
            type="button"
            onClick={() => setHidden((v) => !v)}
            className="min-h-11 rounded-full border-2 border-bark px-4 text-sm font-bold transition-transform active:scale-95"
          >
            {hidden ? "Show amounts" : "Hide amounts"}
          </button>
        </div>

        <form onSubmit={submit} className="mt-8 max-w-[34rem]">
          <label htmlFor="spend" className="font-bold">
            Spend some of it
          </label>
          <div className="mt-2 flex rounded-full bg-white p-1.5 focus-within:outline-3 focus-within:outline-offset-4 focus-within:outline-bark">
            <input
              id="spend"
              value={text}
              onChange={(e) => setText(e.target.value)}
              placeholder="35 waakye"
              autoComplete="off"
              maxLength={60}
              aria-describedby="spend-note"
              className="min-h-12 min-w-0 flex-1 bg-transparent px-5 text-lg font-semibold outline-none shadow-none placeholder:text-bark/60"
            />
            <button className="min-h-12 rounded-full bg-bark px-6 text-lg font-bold text-white transition-transform active:scale-95">
              Log it
            </button>
          </div>
          <div className="mt-3 flex flex-wrap gap-2">
            {EXAMPLES.map((example) => (
              <button
                key={example}
                type="button"
                onClick={() => log(example)}
                className="min-h-11 rounded-full bg-bark/12 px-4 font-semibold transition-transform active:scale-95"
              >
                {example}
              </button>
            ))}
            {left !== LEFT_AT_START && (
              <button
                type="button"
                onClick={() => {
                  setLeft(LEFT_AT_START);
                  setNote("Back to the start.");
                }}
                className="min-h-11 px-3 font-bold underline underline-offset-4"
              >
                Start again
              </button>
            )}
          </div>
          <p id="spend-note" role="status" className="mt-4 min-h-[3em] max-w-[26rem] font-semibold">
            {hidden ? "Amounts are hidden, and he isn't looking either." : note}
          </p>
        </form>
      </div>
    </section>
  );
}
