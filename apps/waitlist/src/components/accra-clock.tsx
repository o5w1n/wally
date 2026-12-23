"use client";

import { useSyncExternalStore } from "react";
import { accraHour, accraTime, isWallySleepy } from "@/lib/accra";

function subscribe(tick: () => void) {
  const timer = window.setInterval(tick, 5000);
  return () => window.clearInterval(timer);
}

export function AccraClock() {
  const time = useSyncExternalStore(subscribe, () => accraTime(), () => null);
  if (!time) return null;
  return (
    <p className="text-right text-sm leading-snug font-semibold">
      <span className="tabular-nums">{time}</span> in Accra.{" "}
      <span className="max-sm:block">{isWallySleepy(accraHour()) ? "Poke him, he'll wake up." : "Go on, poke him."}</span>
    </p>
  );
}
