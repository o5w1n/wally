import { ASPECT, EYE, POSES, PROFILE, type Mood } from "./pose";

const W = 100;
const H = W * ASPECT;

function bodyPath(): string {
  const right = PROFILE.map(([y, x]) => [W / 2 + x * W, y * H]);
  const left = PROFILE.slice(1, -1)
    .reverse()
    .map(([y, x]) => [W / 2 - x * W, y * H]);
  const p = [...right, ...left];
  const n = p.length;
  const f = (v: number) => v.toFixed(1);
  let d = `M${f(p[0][0])} ${f(p[0][1])}`;
  for (let i = 0; i < n; i++) {
    const [a, b, c, e] = [p[(i - 1 + n) % n], p[i], p[(i + 1) % n], p[(i + 2) % n]];
    d += `C${f(b[0] + (c[0] - a[0]) / 6)} ${f(b[1] + (c[1] - a[1]) / 6)} ${f(c[0] - (e[0] - b[0]) / 6)} ${f(c[1] - (e[1] - b[1]) / 6)} ${f(c[0])} ${f(c[1])}`;
  }
  return `${d}Z`;
}

const BODY = bodyPath();
const round = (v: number) => Number(v.toFixed(2));

/** The flat Wally from the app: used for first paint, without WebGL and without JavaScript. */
export function WallyFlat({ mood = "content", className }: { mood?: Mood; className?: string }) {
  const pose = POSES[mood];
  const ew = EYE.w * W;
  const eh = EYE.h * H * pose.eyeScaleY;
  const ey = (EYE.y + pose.eyeDy) * H;
  const eyes = [EYE.left, EYE.right].map((x) => (x + pose.eyeDx) * W);

  return (
    <svg viewBox={`0 0 ${W} ${round(H)}`} className={className} aria-hidden="true" overflow="visible">
      <path d={BODY} fill="#FFE5E5" />
      {eyes.map((x, i) =>
        i === 1 && pose.wink > 0 ? (
          <path
            key={i}
            d={`M${round(x - ew * 0.95)} ${round(ey + ew * 0.35)}Q${round(x)} ${round(ey - ew * 1.05)} ${round(x + ew * 0.95)} ${round(ey + ew * 0.35)}`}
            fill="none"
            stroke="#242424"
            strokeWidth={round(ew * 0.62)}
            strokeLinecap="round"
          />
        ) : (
          <rect
            key={i}
            x={round(x - ew / 2)}
            y={round(ey - eh / 2)}
            width={round(ew)}
            height={round(eh)}
            rx={round(ew / 2)}
            fill="#242424"
          />
        ),
      )}
      {pose.paws > 0 &&
        eyes.map((x, i) => (
          <rect
            key={`paw-${i}`}
            x={round(x - W * 0.135)}
            y={round(ey - H * 0.18)}
            width={round(W * 0.27)}
            height={round(H * 0.36)}
            rx={round(W * 0.135)}
            fill="#F2B8B8"
          />
        ))}
    </svg>
  );
}
