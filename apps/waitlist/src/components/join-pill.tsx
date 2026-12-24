"use client";

import { useEffect, useState } from "react";

/** The way to the form from the middle of the page, where neither of the other two buttons is on screen. */
export function JoinPill() {
  const [shown, setShown] = useState(false);

  useEffect(() => {
    const onScreen = new Set<Element>();
    const observer = new IntersectionObserver((entries) => {
      for (const { target, isIntersecting } of entries) {
        if (isIntersecting) onScreen.add(target);
        else onScreen.delete(target);
      }
      setShown(onScreen.size === 0);
    });
    document.querySelectorAll('[data-scene="hero"], [data-scene="join"]').forEach((el) => observer.observe(el));
    return () => observer.disconnect();
  }, []);

  return (
    <a
      href="#join"
      inert={!shown}
      className={`fixed top-3 right-4 z-30 inline-flex min-h-11 items-center rounded-full bg-night px-5 font-bold text-white transition-[opacity,scale] duration-200 active:scale-95 md:top-6 md:right-10 ${shown ? "" : "scale-90 opacity-0"}`}
    >
      Join the waitlist
    </a>
  );
}
