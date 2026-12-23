import { accraHour, isWallySleepy } from "@/lib/accra";
import { STILL } from "@/lib/motion";
import { wally, type Point, type SceneId } from "./bus";
import { ASPECT, POSES, POSE_FIELDS, PROFILE, type Mood, type Pose } from "./pose";
import { createRenderer, type Frame } from "./renderer";

type Vec3 = [number, number, number];

interface SceneLook {
  bounce: Vec3;
  pitch: number;
  eyeDy: number;
  shadow: number;
  mood: Mood;
}

const hex = (h: string): Vec3 => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255) as Vec3;

const LOOKS: Record<SceneId, SceneLook> = {
  hero: { bounce: hex("#0a5749"), pitch: -0.3, eyeDy: -0.07, shadow: 0, mood: "content" },
  read: { bounce: hex("#eef3f1"), pitch: 0, eyeDy: 0, shadow: 1, mood: "content" },
  day: { bounce: hex("#e39a66"), pitch: 0, eyeDy: 0, shadow: 1, mood: "content" },
  secret: { bounce: hex("#0a0a0a"), pitch: -0.12, eyeDy: -0.03, shadow: 0, mood: "content" },
  join: { bounce: hex("#66e3cc"), pitch: 0, eyeDy: 0, shadow: 1, mood: "content" },
};

const clamp = (v: number, lo = 0, hi = 1) => Math.min(Math.max(v, lo), hi);
const mix = (a: number, b: number, t: number) => a + (b - a) * t;
const smooth = (lo: number, hi: number, v: number) => {
  const t = clamp((v - lo) / (hi - lo));
  return t * t * (3 - 2 * t);
};

/** A damped spring. `z` below 1 overshoots. */
class Spring {
  v = 0;
  constructor(
    public x: number,
    private readonly w: number,
    private readonly z: number,
  ) {}
  step(target: number, dt: number) {
    this.v += (this.w * this.w * (target - this.x) - 2 * this.z * this.w * this.v) * dt;
    this.x += this.v * dt;
  }
  snap(target: number) {
    this.x = target;
    this.v = 0;
  }
  resting(target: number) {
    return Math.abs(target - this.x) < 0.0006 && Math.abs(this.v) < 0.004;
  }
}

/** Half-width of his body at a height above his base, in body widths. */
function radiusAt(height: number) {
  const y = clamp(1 - height / ASPECT);
  const i = PROFILE.findIndex(([py]) => py >= y);
  if (i <= 0) return 0;
  const [y0, r0] = PROFILE[i - 1];
  const [y1, r1] = PROFILE[i];
  return mix(r0, r1, (y - y0) / (y1 - y0));
}

/** Swaps in the flat drawings, which CSS keeps hidden while scripts run. */
export const showFlatWally = () => document.documentElement.classList.add("wally-flat-on");

interface Box {
  cx: number;
  baseY: number;
  width: number;
}

interface Scene {
  id: SceneId;
  section: HTMLElement;
  anchor: HTMLElement;
}

/** Puts Wally on the canvas and keeps him alive. Returns null when WebGL2 isn't available. */
export function startStage(canvas: HTMLCanvasElement): (() => void) | null {
  const renderer = createRenderer(canvas);
  if (!renderer) return null;

  const scenes: Scene[] = [...document.querySelectorAll<HTMLElement>("[data-scene]")].flatMap((section) => {
    const anchor = section.querySelector<HTMLElement>("[data-wally]");
    return anchor ? [{ id: section.dataset.scene as SceneId, section, anchor }] : [];
  });
  if (scenes.length === 0) return null;

  const abort = new AbortController();
  const { signal } = abort;
  const reducedQuery = matchMedia("(prefers-reduced-motion: reduce)");
  let reduced = reducedQuery.matches;
  const stillQuery = matchMedia(STILL);

  const pose = Object.fromEntries(
    POSE_FIELDS.map((k) => [k, new Spring(POSES.content[k], k === "paws" ? 17 : 14, k === "paws" ? 0.62 : 0.85)]),
  ) as Record<keyof Pose, Spring>;
  const yaw = new Spring(0, 9, 0.8);
  const pitch = new Spring(0, 9, 0.8);
  const stretch = new Spring(0, 15, 0.28);
  const lean = new Spring(0, 11, 0.3);
  const dent = new Spring(0, 24, 0.22);
  const rise = new Spring(reduced ? 1 : 0, 6.5, 0.62);

  let dentAt: Vec3 = [0, 0.4, 0.4];
  let pressed = false;
  let pointer: Point | null = null;
  let pointerAt = 0;
  let wokenAt = -Infinity;
  let hopAt = -Infinity;
  let hopHeight = 0;
  let landed = true;
  let blinkAt = -Infinity;
  let blinkTimer = 0;
  let last = 0;
  let raf = 0;
  let previous: Box | null = null;
  let box: Box = { cx: 0, baseY: 0, width: 1 };

  const readBox = (scene: Scene, vw: number, vh: number): { box: Box; studio: number; bounce: Vec3 } => {
    const r = scene.anchor.getBoundingClientRect();
    const full: Box = { cx: r.left + r.width / 2, baseY: r.bottom, width: r.width };
    const look = LOOKS[scene.id];
    if (scene.id !== "secret") return { box: full, studio: 1, bounce: look.bounce };

    // The room goes dark, then the camera walks right up to his face.
    const s = scene.section.getBoundingClientRect();
    // Without motion there are two pictures: him in the dark, then his face.
    const face = scene.anchor.parentElement?.getBoundingClientRect().top ?? 0;
    const p = stillQuery.matches ? Number(face < vh * 0.5) : clamp(-s.top / Math.max(s.height - vh, 1));
    const z = smooth(0.2, 0.62, p);
    const far = Math.min(vw * 0.42, vh * 0.42);
    const width = far * (full.width / far) ** z;
    const lit = smooth(0.26, 0.6, p);
    const blush = hex("#d98f8f");
    return {
      box: {
        cx: mix(vw / 2, full.cx, z),
        baseY: mix((stillQuery.matches ? s.top : Math.max(s.top, 0)) + vh * 0.8, full.baseY, z),
        width,
      },
      studio: lit,
      bounce: look.bounce.map((c, i) => mix(c, blush[i], lit * 0.8)) as Vec3,
    };
  };

  function frame(now: number) {
    raf = 0;
    const dt = Math.min((now - last) / 1000 || 1 / 60, 1 / 24);
    last = now;
    const vw = canvas.clientWidth;
    const vh = canvas.clientHeight;

    // Which scene is on, and how far into the next one are we?
    let i = 0;
    while (i < scenes.length - 1 && scenes[i + 1].section.getBoundingClientRect().top <= 0) i++;
    const from = scenes[i];
    const to = scenes[Math.min(i + 1, scenes.length - 1)];
    const raw = from === to ? 0 : clamp(1 - to.section.getBoundingClientRect().top / vh);
    // The headline sits on his face in the secret scene, so he carries it most of the way out before letting go.
    const carrying = from.id === "secret";
    const t = reduced ? Number(raw > (carrying ? 0.8 : 0.5)) : smooth(carrying ? 0.42 : 0.08, 0.92, raw);
    if (carrying) from.section.style.setProperty("--let-go", t.toFixed(3));
    const a = readBox(from, vw, vh);
    const b = t > 0 ? readBox(to, vw, vh) : a;
    const la = LOOKS[from.id];
    const lb = LOOKS[to.id];
    const current = t > 0.5 ? to.id : from.id;

    box = {
      cx: mix(a.box.cx, b.box.cx, t),
      baseY: mix(a.box.baseY, b.box.baseY, t),
      width: a.box.width * (b.box.width / a.box.width) ** t,
    };

    let mood = wally.bus.moods[current] ?? LOOKS[current].mood;
    if (current === "hero" && isWallySleepy(accraHour()) && now - wokenAt > 7000) mood = "sleepy";

    // Gaze: what the page points him at first, then the pointer, then straight ahead.
    const directed = wally.bus.gaze[current]?.() ?? null;
    const watching = directed ?? (pointer && now - pointerAt < 3500 ? pointer : null);
    let ty = 0;
    let tp = mix(la.pitch, lb.pitch, t);
    if (watching && !(reduced && !directed)) {
      const eyeY = box.baseY - 0.4 * ASPECT * box.width;
      const reach = Math.max(vw, vh) * 0.55;
      ty = clamp((watching.x - box.cx) / reach, -1, 1) * 0.42;
      tp += clamp((watching.y - eyeY) / reach, -1, 1) * (current === "secret" ? 0.12 : 0.34);
    }

    const target: Pose = { ...POSES[mood] };
    target.eyeDx += ty * 0.09;
    // The hero crops him at the chin, so sleepy eyes have to sit higher to be seen.
    if (current === "hero" && mood === "sleepy") target.eyeDy -= 0.12;
    target.eyeDy += mix(la.eyeDy, lb.eyeDy, t) + (tp - mix(la.pitch, lb.pitch, t)) * 0.08;

    // Motion of the page pushes on him.
    const vy = previous ? (box.baseY - previous.baseY) / box.width / dt : 0;
    const vx = previous ? (box.cx - previous.cx) / box.width / dt : 0;
    previous = { ...box };

    let lift = 0;
    let settled = true;
    if (reduced) {
      for (const k of POSE_FIELDS) pose[k].snap(target[k]);
      yaw.snap(ty);
      pitch.snap(tp);
      for (const s of [stretch, lean, dent]) s.snap(0);
      rise.snap(1);
    } else {
      for (let n = 0; n < 2; n++) {
        const h = dt / 2;
        for (const k of POSE_FIELDS) pose[k].step(target[k], h);
        yaw.step(ty, h);
        pitch.step(tp, h);
        stretch.step(clamp(vy * 0.035, -0.09, 0.09), h);
        lean.step(clamp(-vx * 0.05, -0.16, 0.16), h);
        dent.step(pressed ? 0.075 : 0, h);
        rise.step(1, h);
      }
      const hopT = (now - hopAt) / 420;
      if (hopT < 1) {
        lift = Math.sin(Math.PI * hopT) * hopHeight;
        settled = false;
      } else if (!landed) {
        landed = true;
        stretch.v -= 7 * hopHeight + 0.4;
      }
      settled &&=
        POSE_FIELDS.every((k) => pose[k].resting(target[k])) &&
        yaw.resting(ty) &&
        pitch.resting(tp) &&
        stretch.resting(0) &&
        lean.resting(0) &&
        dent.resting(pressed ? 0.075 : 0) &&
        rise.resting(1);
    }

    const out = Object.fromEntries(POSE_FIELDS.map((k) => [k, pose[k].x])) as unknown as Pose;
    out.wink = clamp(out.wink);
    out.lid = Math.max(out.lid, 0);
    out.brows = clamp(out.brows);
    out.peek = clamp(out.peek);
    out.dy -= lift;
    const s = clamp(stretch.x, -0.16, 0.16) + lift * 0.6;
    out.squashY *= 1 + s;
    out.squashX *= 1 - s * 0.55;

    const blinkT = (now - blinkAt) / 150;
    if (blinkT < 1) {
      out.eyeScaleY *= 1 - 0.95 * Math.sin(Math.PI * blinkT);
      settled = false;
    }

    // He blinks as the lights come up. His eyes swap from glowing to dark while they are shut.
    const studio = mix(a.studio, b.studio, t);
    if (!reduced && current === "secret") out.eyeScaleY *= clamp(Math.abs(studio - 0.35) / 0.16, 0.04, 1);

    const height = box.width * ASPECT;
    const f: Frame = {
      cx: box.cx,
      baseY: box.baseY + (1 - rise.x) * height * 0.75,
      width: box.width,
      pose: out,
      yaw: yaw.x,
      pitch: pitch.x,
      lean: lean.x,
      dent: [...dentAt, dent.x],
      bounce: a.bounce.map((c, n) => mix(c, b.bounce[n], t)) as Vec3,
      studio,
      shadow: mix(la.shadow, lb.shadow, t),
      groundY: box.baseY,
    };
    renderer?.draw(f);

    const attentive = Boolean(watching) && !directed;
    if (!settled || attentive || Math.abs(vy) + Math.abs(vx) > 0.001) wake();
  }

  function wake() {
    if (!raf && !document.hidden) {
      if (performance.now() - last > 100) {
        last = performance.now() - 16;
        previous = null;
      }
      raf = requestAnimationFrame(frame);
    }
  }

  function scheduleBlink() {
    window.clearTimeout(blinkTimer);
    if (reduced) return;
    blinkTimer = window.setTimeout(
      () => {
        blinkAt = performance.now();
        wake();
        scheduleBlink();
      },
      2600 + Math.random() * 3800,
    );
  }

  function pokeAt(x: number, y: number): Vec3 | null {
    const px = (x - box.cx) / box.width;
    const py = (box.baseY - y) / box.width;
    if (py < 0 || py > ASPECT) return null;
    const r = radiusAt(py);
    return Math.abs(px) < r ? [px, py, Math.sqrt(r * r - px * px) * 0.86] : null;
  }

  const on = (target: EventTarget, type: string, fn: (e: Event) => void) =>
    target.addEventListener(type, fn, { passive: true, signal });

  on(window, "scroll", wake);
  on(window, "resize", () => {
    renderer.resize();
    wake();
  });
  on(window, "pointermove", (e) => {
    const { clientX, clientY } = e as PointerEvent;
    pointer = { x: clientX, y: clientY };
    pointerAt = performance.now();
    wake();
  });
  on(window, "pointerdown", (e) => {
    const { clientX, clientY, target } = e as PointerEvent;
    pointer = { x: clientX, y: clientY };
    pointerAt = performance.now();
    wake();
    if (target instanceof Element && target.closest("a, button, input, label")) return;
    const hit = pokeAt(clientX, clientY);
    if (!hit) return;
    dentAt = hit;
    pressed = true;
    wokenAt = performance.now();
  });
  for (const type of ["pointerup", "pointercancel"]) {
    on(window, type, () => {
      if (!pressed) return;
      pressed = false;
      wake();
    });
  }
  on(document, "visibilitychange", wake);
  on(reducedQuery, "change", () => {
    reduced = reducedQuery.matches;
    scheduleBlink();
    wake();
  });
  on(canvas, "webglcontextlost", showFlatWally);

  const observer = new ResizeObserver(wake);
  observer.observe(document.body);

  wally.bus.wake = wake;
  wally.bus.hop = (height) => {
    if (!reduced) {
      hopAt = performance.now();
      hopHeight = height;
      landed = false;
    }
    wake();
  };

  scheduleBlink();
  wake();

  return () => {
    abort.abort();
    observer.disconnect();
    window.clearTimeout(blinkTimer);
    cancelAnimationFrame(raf);
    wally.bus.wake = () => {};
    wally.bus.hop = () => {};
  };
}
