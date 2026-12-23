"use client";

import { useEffect, useRef } from "react";
import { showFlatWally, startStage } from "./stage";

/** One canvas behind the text and in front of the scenery. Decorative, so hidden from screen readers. */
export function WallyStage() {
  const canvas = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    if (!canvas.current) return;
    const stop = startStage(canvas.current);
    if (!stop) showFlatWally();
    return stop ?? undefined;
  }, []);

  return <canvas ref={canvas} aria-hidden="true" className="wally-canvas" />;
}
