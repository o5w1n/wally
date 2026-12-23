"use client";

import { createScope, createTimeline, onScroll } from "animejs";
import { useEffect, useRef } from "react";
import { STILL } from "@/lib/motion";
import { WallyFlat } from "@/wally/wally-flat";

export function SecretScene() {
  const root = useRef<HTMLElement>(null);

  useEffect(() => {
    const section = root.current;
    if (!section) return;
    const scope = createScope({ root: section, mediaQueries: { still: STILL } }).add((self) => {
      if (self?.matches.still) return;
      createTimeline({
        defaults: { ease: "linear" },
        autoplay: onScroll({ target: section, enter: "top top", leave: "bottom bottom", sync: true }),
      })
        .add("[data-question]", { opacity: [0, 1], duration: 50 }, 0)
        .add("[data-question]", { opacity: 0, y: "-2rem", duration: 80 }, 220)
        .add(".wally-flat", { opacity: [0, 1], duration: 200 }, 300)
        .add("[data-answer]", { opacity: [0, 1], duration: 60 }, 640)
        .add("[data-proof]", { opacity: [0, 1], duration: 60 }, 760)
        .add({ duration: 180 }, 820);
    });
    return () => {
      scope.revert();
    };
  }, []);

  return (
    <section ref={root} data-scene="secret" className="scene-secret relative bg-black">
      <div className="scene-stick above-wally">
        <div data-question className="secret-question px-5 text-center text-blush">
          <h2 className="display mx-auto max-w-[16ch] text-[clamp(2rem,min(6vw,9svh),5.5rem)] text-balance">
            He&rsquo;s read all your MoMo messages. Who could he tell?
          </h2>
        </div>
        <div className="secret-face">
          <div data-wally className="wally-spot spot-secret">
            <WallyFlat className="wally-flat" />
          </div>
          <div className="secret-answer text-center">
            <h2 data-answer className="secret-mouth display px-5 text-[clamp(2.5rem,8.4vw,8.5rem)] text-night">
              He has no mouth.
            </h2>
            <p
              data-proof
              className="secret-proof mx-auto max-w-[38rem] px-5 text-lg font-semibold text-balance text-blush min-[900px]:text-xl min-[900px]:text-night"
            >
              The app is built without internet access. Android won&rsquo;t let it send your messages to anyone, and that
              includes us.
            </p>
          </div>
        </div>
      </div>
    </section>
  );
}
