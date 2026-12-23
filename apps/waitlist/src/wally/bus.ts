import type { Mood } from "./pose";

export type SceneId = "hero" | "read" | "day" | "secret" | "join";

export interface Point {
  x: number;
  y: number;
}

interface Bus {
  moods: Partial<Record<SceneId, Mood>>;
  /** Where he looks in a scene when the page, not the pointer, has his attention. */
  gaze: Partial<Record<SceneId, () => Point | null>>;
  wake: () => void;
  hop: (height: number) => void;
}

const bus: Bus = { moods: {}, gaze: {}, wake: () => {}, hop: () => {} };

/** The page's side of the conversation with Wally. Safe to call before he exists. */
export const wally = {
  bus,
  setMood(scene: SceneId, mood: Mood) {
    bus.moods[scene] = mood;
    bus.wake();
  },
  setGaze(scene: SceneId, gaze: (() => Point | null) | null) {
    if (gaze) bus.gaze[scene] = gaze;
    else delete bus.gaze[scene];
    bus.wake();
  },
  hop(height = 0.1) {
    bus.hop(height);
  },
};
