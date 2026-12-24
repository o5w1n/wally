import { ASPECT, EYE, PROFILE, type Pose } from "./pose";

type Vec3 = [number, number, number];

/** Everything the renderer needs for one frame. Lengths are CSS pixels. */
export interface Frame {
  cx: number;
  baseY: number;
  width: number;
  pose: Pose;
  yaw: number;
  pitch: number;
  /** Sideways shear, as if his base were stuck to the ground. */
  lean: number;
  /** Poke: object-space point and depth. */
  dent: [number, number, number, number];
  /** Colour the page bounces back onto him, 0..1 RGB. */
  bounce: Vec3;
  /** 1 is a bright studio, 0 is a dark room with a rim light. */
  studio: number;
  shadow: number;
  /** Ground the shadow falls on. It stays put when he hops. */
  groundY: number;
}

const BODY_VS = `#version 300 es
precision highp float;
layout(location=0) in vec3 aPos;
layout(location=1) in vec3 aNor;
uniform vec2 uView;
uniform vec4 uBox;      // centre x, base y, width, perspective
uniform vec4 uTurn;     // yaw, pitch, tilt, lean
uniform vec2 uSquash;
uniform vec4 uDent;
uniform vec3 uOffset;
uniform vec3 uScale;
out vec3 vObj;
out vec3 vNor;
const float ASPECT = ${ASPECT.toFixed(5)};

void main() {
  vec3 p = aPos * uScale + uOffset;
  vec3 n = normalize(aNor / uScale);
  vObj = p;

  vec3 q = p - uDent.xyz;
  float g = uDent.w * exp(-dot(q, q) / 0.05);
  vec3 grad = q * (-40.0) * g;
  p -= n * g;
  n = normalize(n + (grad - n * dot(grad, n)));

  // Turn around his middle so his base stays put when he looks up.
  vec3 c = vec3(0.0, 0.42 * ASPECT, 0.0);
  p -= c;
  float cp = cos(uTurn.y), sp = sin(uTurn.y), cy = cos(uTurn.x), sy = sin(uTurn.x);
  mat3 rx = mat3(1.0, 0.0, 0.0, 0.0, cp, sp, 0.0, -sp, cp);
  mat3 ry = mat3(cy, 0.0, -sy, 0.0, 1.0, 0.0, sy, 0.0, cy);
  mat3 r = ry * rx;
  p = r * p + c;
  n = r * n;

  p.x += uTurn.w * p.y * p.y;
  n = normalize(n - vec3(0.0, 2.0 * uTurn.w * p.y * n.x, 0.0));
  p.xy *= uSquash;
  p.z *= uSquash.x;
  n = normalize(vec3(n.xy / uSquash, n.z / uSquash.x));

  float ct = cos(-uTurn.z), st = sin(-uTurn.z);
  mat2 rt = mat2(ct, st, -st, ct);
  p.xy = rt * p.xy;
  n.xy = rt * n.xy;
  vNor = n;

  float s = 1.0 / (1.0 - p.z * uBox.w);
  vec2 px = vec2(uBox.x + p.x * s * uBox.z, uBox.y - ((p.y - 0.4) * s + 0.4) * uBox.z);
  gl_Position = vec4(px.x / uView.x * 2.0 - 1.0, 1.0 - px.y / uView.y * 2.0, -p.z * 0.5, 1.0);
}`;

const BODY_FS = `#version 300 es
precision highp float;
in vec3 vObj;
in vec3 vNor;
uniform vec3 uBounce;
uniform float uStudio;
uniform float uPaw;
uniform vec4 uEyeA;   // dx, dy, scaleY, lid
uniform vec3 uEyeB;   // wink, brows, peek
out vec4 frag;
const float H = ${ASPECT.toFixed(5)};
const vec2 EYE_SIZE = vec2(${EYE.w}, ${EYE.h} * H);

float pill(vec2 p, vec2 size) {
  float r = size.x * 0.5;
  if (size.y < size.x) {
    float k = size.x / max(size.y, 0.004);
    return (length(vec2(p.x, p.y * k)) - r) / k;
  }
  p.y -= clamp(p.y, r - size.y * 0.5, size.y * 0.5 - r);
  return length(p) - r;
}
float seg(vec2 p, vec2 a, vec2 b, float r) {
  vec2 pa = p - a, ba = b - a;
  return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r;
}
float ink(float d) {
  float w = fwidth(d);
  return 1.0 - smoothstep(-w, w, d);
}

float face(vec2 p) {
  float ew = EYE_SIZE.x;
  float eh = EYE_SIZE.y * uEyeA.z;
  float y = (1.0 - ${EYE.y} - uEyeA.y) * H;
  vec2 l = p - vec2(${EYE.left} - 0.5 + uEyeA.x, y);
  vec2 r = p - vec2(${EYE.right} - 0.5 + uEyeA.x, y);

  float left = ink(pill(l, vec2(ew, eh)));
  float open = ink(pill(r, vec2(ew * (1.0 + 0.35 * uEyeB.z), eh * (1.0 - 0.5 * uEyeB.z) * (1.0 - uEyeB.x))));
  if (uEyeB.x > 0.95) open = 0.0;

  // Happy closed eye: the app's curve, drawn as short round-ended strokes.
  float right = open;
  if (uEyeB.x > 0.01) {
    float arc = 1.0;
    vec2 a = vec2(-0.95, -0.35) * ew;
    for (int i = 1; i <= 10; i++) {
      float x = -0.95 + 0.19 * float(i);
      vec2 b = vec2(x, 0.35 - 0.7756 * x * x) * ew;
      arc = min(arc, seg(r, a, b, 0.31 * ew));
      a = b;
    }
    right = max(open, ink(arc) * uEyeB.x);
  }

  float lidY = eh * (0.5 - uEyeA.w);
  float fw = fwidth(p.y);
  float lid = uEyeA.w > 0.001 ? 1.0 - smoothstep(lidY - fw, lidY + fw, l.y) : 1.0;
  float m = max(left, right) * lid;

  if (uEyeB.y > 0.01) {
    float top = eh * 0.5 + ew * 0.75;
    float b1 = seg(l, vec2(-0.6 * ew, top - 0.1 * ew), vec2(0.55 * ew, top + 0.3 * ew), 0.21 * ew);
    float b2 = seg(r, vec2(0.6 * ew, top - 0.1 * ew), vec2(-0.55 * ew, top + 0.3 * ew), 0.21 * ew);
    m = max(m, ink(min(b1, b2)) * uEyeB.y);
  }
  return m;
}

vec3 toLinear(vec3 c) { return pow(c, vec3(2.2)); }

void main() {
  vec3 n = normalize(vNor);
  vec3 skin = toLinear(mix(vec3(1.0, 0.878, 0.875), vec3(0.949, 0.70, 0.70), uPaw));
  vec3 flesh = toLinear(vec3(0.93, 0.47, 0.44));
  vec3 bounce = toLinear(uBounce);

  vec3 L = normalize(vec3(-0.45, 0.8, 0.62));
  float ndl = dot(n, L);
  float wrap = clamp((ndl + 0.55) / 1.55, 0.0, 1.0);
  float lit = wrap * wrap * (3.0 - 2.0 * wrap);

  // Light bleeds red through the turn of the form, as it does in skin and soft vinyl.
  float bleed = smoothstep(0.0, 0.45, lit) * (1.0 - smoothstep(0.35, 0.95, lit));
  vec3 day = skin * mix(vec3(0.52, 0.30, 0.31), vec3(1.0), lit);
  day = mix(day, flesh * (0.6 + 0.5 * lit), bleed * 0.22);

  float down = clamp(0.5 - 0.5 * n.y, 0.0, 1.0);
  day = mix(day, skin * bounce * 1.25 + bounce * 0.06, down * down * 0.62);
  float fres = pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0);
  day += bounce * fres * 0.35;
  day += pow(max(dot(n, normalize(L + vec3(0.0, 0.0, 1.0))), 0.0), 26.0) * 0.07;

  // Dark room: one hard rim from behind, almost nothing on the face.
  float rim = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.2) * smoothstep(-0.35, 0.7, n.y + 0.35 * n.x);
  vec3 night = skin * (0.018 + 0.05 * max(n.y, 0.0)) + skin * rim * 0.95;

  // The light comes up warm, like a lamp, instead of fading through grey.
  float dusk = 4.0 * uStudio * (1.0 - uStudio);
  vec3 col = mix(night, day, uStudio) * mix(vec3(1.0), vec3(1.35, 0.84, 0.76), dusk * 0.6);

  if (uPaw < 0.5 && vObj.z > 0.0) {
    float glint = pow(max(dot(n, normalize(L + vec3(0.1, 0.35, 1.0))), 0.0), 60.0);
    vec3 eye = vec3(0.017) + 0.05 * uStudio * glint;
    // In the dark his eyes are the part you can see.
    eye = mix(skin * 0.9, eye, step(0.35, uStudio));
    col = mix(col, eye, face(vObj.xy));
  }

  frag = vec4(pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2)), 1.0);
}`;

const SHADOW_VS = `#version 300 es
precision highp float;
const vec2 Q[4] = vec2[4](vec2(-1.0,-1.0), vec2(1.0,-1.0), vec2(-1.0,1.0), vec2(1.0,1.0));
uniform vec2 uView;
uniform vec4 uRect;
out vec2 vP;
void main() {
  vP = Q[gl_VertexID];
  vec2 px = uRect.xy + vP * uRect.zw;
  gl_Position = vec4(px.x / uView.x * 2.0 - 1.0, 1.0 - px.y / uView.y * 2.0, 0.999, 1.0);
}`;

const SHADOW_FS = `#version 300 es
precision highp float;
in vec2 vP;
uniform vec4 uTint;
out vec4 frag;
void main() {
  float a = pow(clamp(1.0 - length(vP), 0.0, 1.0), 1.7) * uTint.a;
  frag = vec4(uTint.rgb * a, a);
}`;

/** Catmull-Rom through the app's silhouette points, resampled evenly. */
function sampleProfile(rings: number): [number, number][] {
  // The second point is a flat-drawing detail that becomes a sharp tip when spun.
  const p = PROFILE.filter((_, i) => i !== 1).map(([y, x]): [number, number] => [x, (1 - y) * ASPECT]);
  const padded = [[-p[1][0], p[1][1]], ...p, [-p[p.length - 2][0], p[p.length - 2][1]]];
  const spans = p.length - 1;
  const out: [number, number][] = [];
  for (let i = 0; i <= rings; i++) {
    const u = (i / rings) * spans;
    const k = Math.min(Math.floor(u), spans - 1);
    const t = u - k;
    const [a, b, c, d] = padded.slice(k, k + 4);
    const at = (j: 0 | 1) =>
      0.5 *
      (2 * b[j] +
        (c[j] - a[j]) * t +
        (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t +
        (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t * t * t);
    out.push([i === 0 || i === rings ? 0 : Math.max(at(0), 0), at(1)]);
  }
  return out;
}

/** Spins a [radius, height] outline around the vertical axis. */
function lathe(outline: [number, number][], segments: number, depth: number) {
  const verts: number[] = [];
  const index: number[] = [];
  const last = outline.length - 1;
  for (let i = 0; i <= last; i++) {
    const [r, y] = outline[i];
    const prev = outline[Math.max(i - 1, 0)];
    const next = outline[Math.min(i + 1, last)];
    const [nr, ny] =
      i === 0 ? [0, 1] : i === last ? [0, -1] : [prev[1] - next[1], next[0] - prev[0]];
    for (let j = 0; j <= segments; j++) {
      const angle = (j / segments) * Math.PI * 2;
      const [s, c] = [Math.sin(angle), Math.cos(angle)];
      const n = [nr * s, ny, (nr * c) / depth];
      const len = Math.hypot(...n) || 1;
      verts.push(r * s, y, r * c * depth, n[0] / len, n[1] / len, n[2] / len);
      if (i < last && j < segments) {
        const k = i * (segments + 1) + j;
        index.push(k, k + segments + 1, k + 1, k + 1, k + segments + 1, k + segments + 2);
      }
    }
  }
  return { verts: new Float32Array(verts), index: new Uint16Array(index) };
}

function link(gl: WebGL2RenderingContext, vs: string, fs: string): WebGLProgram | null {
  const program = gl.createProgram();
  for (const [type, source] of [
    [gl.VERTEX_SHADER, vs],
    [gl.FRAGMENT_SHADER, fs],
  ] as const) {
    const shader = gl.createShader(type);
    if (!shader) return null;
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
    gl.deleteShader(shader);
  }
  gl.linkProgram(program);
  if (gl.getProgramParameter(program, gl.LINK_STATUS)) return program;
  if (process.env.NODE_ENV !== "production") console.error(gl.getProgramInfoLog(program));
  return null;
}

function uniformLookup(gl: WebGL2RenderingContext, program: WebGLProgram) {
  const cache = new Map<string, WebGLUniformLocation | null>();
  return (name: string) => {
    if (!cache.has(name)) cache.set(name, gl.getUniformLocation(program, name));
    return cache.get(name) ?? null;
  };
}

const mix = (a: number, b: number, t: number) => a + (b - a) * t;

export interface Renderer {
  resize(): void;
  draw(frame: Frame): void;
}

export function createRenderer(canvas: HTMLCanvasElement): Renderer | null {
  const gl = canvas.getContext("webgl2", { alpha: true, antialias: true, premultipliedAlpha: true });
  if (!gl) return null;
  const body = link(gl, BODY_VS, BODY_FS);
  const shadow = link(gl, SHADOW_VS, SHADOW_FS);
  if (!body || !shadow) return null;
  const u = uniformLookup(gl, body);
  const su = uniformLookup(gl, shadow);

  const upload = (m: ReturnType<typeof lathe>) => {
    const vao = gl.createVertexArray();
    gl.bindVertexArray(vao);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, m.verts, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 24, 0);
    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 3, gl.FLOAT, false, 24, 12);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, m.index, gl.STATIC_DRAW);
    gl.bindVertexArray(null);
    return { vao, count: m.index.length };
  };

  const bodyMesh = upload(lathe(sampleProfile(72), 96, 0.86));
  // Slightly squared, so the paws read as mitts instead of balls.
  const squared = (v: number) => Math.sign(v) * Math.abs(v) ** 0.82;
  const pawMesh = upload(
    lathe(
      Array.from({ length: 25 }, (_, i): [number, number] => {
        const a = (i / 24) * Math.PI;
        return [i === 24 ? 0 : squared(Math.sin(a)), squared(Math.cos(a))];
      }),
      32,
      1,
    ),
  );

  let vw = 1;
  let vh = 1;

  function resize() {
    if (!gl) return;
    vw = canvas.clientWidth || 1;
    vh = canvas.clientHeight || 1;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = Math.round(vw * dpr);
    canvas.height = Math.round(vh * dpr);
    gl.viewport(0, 0, canvas.width, canvas.height);
  }

  function drawShadow(gl: WebGL2RenderingContext, f: Frame) {
    const lift = Math.max(f.groundY - f.baseY, 0) / f.width;
    gl.useProgram(shadow);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.disable(gl.DEPTH_TEST);
    gl.uniform2f(su("uView"), vw, vh);
    gl.uniform4f(su("uRect"), f.cx, f.groundY - f.width * 0.015, f.width * (0.62 + lift * 0.5), f.width * 0.085);
    gl.uniform4f(
      su("uTint"),
      f.bounce[0] * 0.12,
      f.bounce[1] * 0.12,
      f.bounce[2] * 0.12,
      f.shadow * Math.max(0.75 - lift * 2.2, 0.12),
    );
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    gl.disable(gl.BLEND);
  }

  function draw(f: Frame) {
    if (!gl) return;
    const { pose } = f;
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    if (f.shadow > 0.01) drawShadow(gl, f);

    gl.enable(gl.DEPTH_TEST);
    gl.useProgram(body);
    gl.uniform2f(u("uView"), vw, vh);
    gl.uniform4f(u("uBox"), f.cx, f.baseY + pose.dy * ASPECT * f.width, f.width, 0.16);
    gl.uniform4f(u("uTurn"), f.yaw, f.pitch, pose.tilt, f.lean);
    gl.uniform2f(u("uSquash"), pose.squashX, pose.squashY);
    gl.uniform4f(u("uDent"), ...f.dent);
    gl.uniform3f(u("uBounce"), ...f.bounce);
    gl.uniform1f(u("uStudio"), f.studio);
    gl.uniform4f(u("uEyeA"), pose.eyeDx, pose.eyeDy, pose.eyeScaleY, pose.lid);
    gl.uniform3f(u("uEyeB"), pose.wink, pose.brows, pose.peek);

    gl.uniform1f(u("uPaw"), 0);
    gl.uniform3f(u("uOffset"), 0, 0, 0);
    gl.uniform3f(u("uScale"), 1, 1, 1);
    gl.bindVertexArray(bodyMesh.vao);
    gl.drawElements(gl.TRIANGLES, bodyMesh.count, gl.UNSIGNED_SHORT, 0);

    if (pose.paws > 0.02) {
      gl.uniform1f(u("uPaw"), 1);
      gl.bindVertexArray(pawMesh.vao);
      const t = pose.paws;
      const restY = (1 - EYE.y - pose.eyeDy) * ASPECT;
      for (const side of [-1, 1]) {
        const lowered = side === 1 ? pose.peek : 0;
        const size = (1 - 0.3 * lowered) * mix(0.55, 1, Math.min(t, 1));
        // Lowered, it rests at the side of his face. Any lower or nearer the middle and it reads as a tongue.
        const x = side === -1 ? EYE.left - 0.51 : EYE.right - 0.47 + 0.2 * lowered;
        // They grow out of his sides, then slide up over his eyes.
        gl.uniform3f(
          u("uOffset"),
          mix(side * 0.33, x + pose.eyeDx, t),
          mix(0.1, restY - 0.09 * ASPECT * lowered, t),
          mix(0.12, 0.395 - 0.14 * lowered, t),
        );
        gl.uniform3f(u("uScale"), 0.135 * size, 0.166 * size, 0.085 * size);
        gl.drawElements(gl.TRIANGLES, pawMesh.count, gl.UNSIGNED_SHORT, 0);
      }
    }
    gl.bindVertexArray(null);
  }

  resize();
  return { resize, draw };
}
