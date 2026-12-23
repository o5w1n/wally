/**
 * Wally's poses, ported from apps/mobile/lib/ui/shared/wally_mascot.dart.
 * That file is the source of truth: every value is a fraction of his body box.
 */
export type Mood =
  | "content"
  | "curious"
  | "concerned"
  | "celebrating"
  | "sleepy"
  | "hiding"
  | "peeking";

export interface Pose {
  dy: number;
  tilt: number;
  squashX: number;
  squashY: number;
  eyeDx: number;
  eyeDy: number;
  eyeScaleY: number;
  lid: number;
  wink: number;
  brows: number;
  paws: number;
  peek: number;
}

const DEG = Math.PI / 180;

const REST: Pose = {
  dy: 0,
  tilt: 0,
  squashX: 1,
  squashY: 1,
  eyeDx: 0,
  eyeDy: 0,
  eyeScaleY: 1,
  lid: 0,
  wink: 0,
  brows: 0,
  paws: 0,
  peek: 0,
};

export const POSES: Record<Mood, Pose> = {
  content: REST,
  curious: { ...REST, dy: -0.04, tilt: 4 * DEG, eyeDx: 0.06, eyeDy: 0.035 },
  concerned: { ...REST, dy: -0.01, eyeScaleY: 1.06, brows: 1 },
  celebrating: { ...REST, dy: -0.03, tilt: -4 * DEG, wink: 1 },
  sleepy: { ...REST, dy: 0.03, squashX: 1.03, squashY: 0.96, eyeDy: 0.03, eyeScaleY: 0.85, lid: 0.58 },
  hiding: { ...REST, dy: 0.03, squashX: 1.02, squashY: 0.97, paws: 1 },
  peeking: { ...REST, dy: 0.01, tilt: 3 * DEG, paws: 1, peek: 1 },
};

export const POSE_FIELDS = Object.keys(REST) as (keyof Pose)[];

/** Body height over body width. */
export const ASPECT = 643 / 699;

export const EYE = { left: 0.34, right: 0.6595, y: 0.603, w: 0.1245, h: 0.3126 } as const;

/** Right half of the silhouette, top to bottom: [y, half-width]. */
export const PROFILE: readonly (readonly [number, number])[] = [
  [0.0, 0.0],
  [0.004, 0.04],
  [0.034, 0.15],
  [0.096, 0.2525],
  [0.159, 0.3197],
  [0.221, 0.3712],
  [0.283, 0.4099],
  [0.345, 0.4428],
  [0.407, 0.4685],
  [0.47, 0.4886],
  [0.532, 0.4986],
  [0.594, 0.5],
  [0.656, 0.4986],
  [0.718, 0.49],
  [0.781, 0.4742],
  [0.843, 0.4428],
  [0.905, 0.3877],
  [0.967, 0.2718],
  [0.992, 0.1388],
  [1.0, 0.0],
];
