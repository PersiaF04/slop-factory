import { AbsoluteFill, Audio, interpolate, OffthreadVideo, Sequence, spring, staticFile } from "remotion";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { SAFE } from "./Trailer";

// The props tools/skit/edit.luau writes: frames are relative to each shot.
type Word = { text: string; from: number; to: number };
type Page = { from: number; to: number; words: Word[] };
export type SkitShot = {
  from: number;
  frames: number;
  clip: string;
  voice?: string;
  beat?: string;
  fx?: "punch" | "shake" | "glitch" | "clang";
  captions: Page[];
};
export type SkitPlan = {
  fps: number;
  width: number;
  height: number;
  durationInFrames: number;
  title: string;
  search: string;
  colors: { primary: string; accent: string };
  captions: { color: string; background: string };
  card: { title: string; event?: string; dates?: string };
  shots: SkitShot[];
};

const FONT = { fontFamily: "sans-serif", fontWeight: 900 } as const;

// Punch: slam in at 130% and settle. Shake: a decaying jitter (clang hits twice as hard).
// Glitch: horizontal tearing, colour shift and static for the hijack's first half-second.
const Footage = ({ shot }: { shot: SkitShot }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const scale =
    shot.fx === "punch" ? interpolate(spring({ frame, fps, config: { damping: 10 } }), [0, 1], [1.3, 1]) : 1;
  const hit = shot.fx === "shake" ? 24 : shot.fx === "clang" ? 48 : 0;
  const decay = interpolate(frame, [0, 12], [1, 0], { extrapolateRight: "clamp" });
  const x = Math.sin(frame * 2.3) * hit * decay;
  const y = Math.cos(frame * 3.1) * hit * decay;
  const glitch = shot.fx === "glitch" && frame < 15;
  const tear = glitch ? ((frame * 37) % 9) * 12 - 48 : 0;
  const flash = shot.fx === "clang" ? interpolate(frame, [0, 5], [0.85, 0], { extrapolateRight: "clamp" }) : 0;
  return (
    <AbsoluteFill style={{ backgroundColor: "black" }}>
      <AbsoluteFill
        style={{
          transform: `translate(${x + tear}px, ${y}px) scale(${scale})`,
          filter: glitch ? `hue-rotate(${frame * 47}deg) saturate(3) contrast(1.6)` : undefined,
        }}
      >
        <OffthreadVideo
          src={staticFile(shot.clip)}
          muted
          style={{ width: "100%", height: "100%", objectFit: "cover" }}
        />
      </AbsoluteFill>
      {glitch ? <Static seed={frame} /> : null}
      {flash > 0 ? <AbsoluteFill style={{ background: "white", opacity: flash }} /> : null}
    </AbsoluteFill>
  );
};

// TV static: SVG turbulence with a new seed every frame, over scanline bars.
const Static = ({ seed }: { seed: number }) => (
  <AbsoluteFill style={{ opacity: 0.55, mixBlendMode: "screen" }}>
    <svg width="100%" height="100%">
      <filter id={`static-${seed}`}>
        <feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves={2} seed={seed} />
        <feColorMatrix type="saturate" values="0" />
      </filter>
      <rect width="100%" height="100%" filter={`url(#static-${seed})`} />
    </svg>
    <AbsoluteFill
      style={{ background: "repeating-linear-gradient(0deg, rgba(0,0,0,0.5) 0 4px, transparent 4px 12px)" }}
    />
  </AbsoluteFill>
);

// Big centred captions, the word being spoken in the accent colour and a touch larger.
const Captions = ({ shot, plan }: { shot: SkitShot; plan: SkitPlan }) => {
  const frame = useCurrentFrame();
  const page = shot.captions.find((p) => frame >= p.from && frame < p.to);
  if (!page) return null;
  return (
    <AbsoluteFill style={{ justifyContent: "flex-end", alignItems: "center", paddingBottom: SAFE.bottom + 80 }}>
      <div
        style={{
          ...FONT,
          maxWidth: 1080 - SAFE.left - SAFE.right,
          padding: "16px 36px",
          borderRadius: 32,
          background: plan.captions.background,
          color: plan.captions.color,
          fontSize: 92,
          display: "flex",
          flexWrap: "wrap",
          justifyContent: "center",
          columnGap: 36,
          textTransform: "uppercase",
        }}
      >
        {page.words.map((word, i) => {
          const live = frame >= word.from && frame < (page.words[i + 1]?.from ?? page.to);
          return (
            <span
              key={i}
              style={{ color: live ? plan.colors.accent : undefined, transform: `scale(${live ? 1.12 : 1})` }}
            >
              {word.text}
            </span>
          );
        })}
      </div>
    </AbsoluteFill>
  );
};

// End card over the gameplay: game name, event, dates and the exact-title search line.
const Card = ({ plan }: { plan: SkitPlan }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const pop = spring({ frame, fps, config: { damping: 12 } });
  const line = (size: number, text?: string, color = "white") =>
    text ? (
      <div style={{ ...FONT, fontSize: size, color, textShadow: "0 8px 0 rgba(0,0,0,0.5)", textAlign: "center" }}>
        {text}
      </div>
    ) : null;
  return (
    <AbsoluteFill style={{ justifyContent: "flex-start", alignItems: "center", paddingTop: SAFE.top + 120, gap: 24 }}>
      <div
        style={{ transform: `scale(${pop})`, display: "flex", flexDirection: "column", alignItems: "center", gap: 20 }}
      >
        {line(150, plan.card.title, plan.colors.accent)}
        {line(64, plan.card.event)}
        {line(72, plan.card.dates)}
        {line(56, plan.search)}
      </div>
    </AbsoluteFill>
  );
};

export const Skit = (plan: SkitPlan) => (
  <AbsoluteFill style={{ backgroundColor: "black" }}>
    {plan.shots.map((shot) => (
      <Sequence key={shot.from} from={shot.from} durationInFrames={shot.frames}>
        <Footage shot={shot} />
        {shot.beat === "card" ? <Card plan={plan} /> : null}
        <Captions shot={shot} plan={plan} />
        {shot.voice ? <Audio src={staticFile(shot.voice)} /> : null}
      </Sequence>
    ))}
  </AbsoluteFill>
);
