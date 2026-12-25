import { AbsoluteFill, Audio, interpolate, OffthreadVideo, Sequence, spring, staticFile } from "remotion";
import { useCurrentFrame, useVideoConfig } from "remotion";
import zones from "./safe.json";

type Zone = { top: number; bottom: number; left: number; right: number };
const platforms: Zone[] = [zones.tiktok, zones.reels, zones.shorts];
// The area no platform's UI covers: the widest inset of each side.
const side = (key: keyof Zone) => Math.max(...platforms.map((zone) => zone[key]));
export const SAFE: Zone = { top: side("top"), bottom: side("bottom"), left: side("left"), right: side("right") };

// `start`: seconds into the capture the shot begins (A/B opening-frame variants).
export type Shot = { kind: string; from: number; frames: number; text: string; clip?: string; start?: number };
export type Plan = {
  fps: number;
  width: number;
  height: number;
  durationInFrames: number;
  title: string;
  colors: { primary: string; accent: string };
  // The exact-title search line burned over every shot (e.g. 'Search "Kite Rush" on Roblox').
  search: string;
  shots: Shot[];
  // Captured gameplay per clip slot, as files under public/ (e.g. { "hook-1": "hook-1.mp4" }).
  clips?: Record<string, string>;
  // ElevenLabs voice-over and transition SFX under public/, written by `lune run tools/trailer`.
  audio?: { voice: string; whoosh: string };
};

const Card = ({ shot, plan }: { shot: Shot; plan: Plan }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const pop = spring({ frame, fps, config: { damping: 12 } });
  const fade = interpolate(frame, [shot.frames - 8, shot.frames], [1, 0], {
    extrapolateLeft: "clamp",
  });
  const clip = shot.clip && plan.clips?.[shot.clip];
  const big = shot.kind === "title" || shot.kind === "cta";
  return (
    <AbsoluteFill
      style={{
        background: `linear-gradient(${160 + frame}deg, ${plan.colors.primary}, ${plan.colors.accent})`,
        opacity: fade,
      }}
    >
      {clip ? <OffthreadVideo src={staticFile(clip)} startFrom={Math.round((shot.start ?? 0) * fps)} muted /> : null}
      <AbsoluteFill
        style={{
          padding: `${SAFE.top}px ${SAFE.right}px ${SAFE.bottom}px ${SAFE.left}px`,
          justifyContent: big ? "center" : "flex-end",
          alignItems: "center",
        }}
      >
        <div
          style={{
            transform: `scale(${pop}) rotate(${(1 - pop) * -8}deg)`,
            padding: "24px 48px",
            borderRadius: 48,
            background: big ? "transparent" : "rgba(0,0,0,0.55)",
            color: "white",
            fontFamily: "sans-serif",
            fontWeight: 900,
            fontSize: big ? 140 : 96,
            textAlign: "center",
            textShadow: "0 8px 0 rgba(0,0,0,0.35)",
            maxWidth: 1080 - SAFE.left - SAFE.right,
          }}
        >
          {shot.text}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};

// Pinned at the top of the safe area, clear of the platforms' bottom captions and buttons.
const SearchBar = ({ plan }: { plan: Plan }) => (
  <AbsoluteFill style={{ justifyContent: "flex-start", alignItems: "center" }}>
    <div
      style={{
        marginTop: SAFE.top,
        padding: "16px 40px",
        borderRadius: 999,
        background: "white",
        color: "black",
        fontFamily: "sans-serif",
        fontWeight: 800,
        fontSize: 48,
        boxShadow: "0 6px 0 rgba(0,0,0,0.35)",
      }}
    >
      {plan.search}
    </div>
  </AbsoluteFill>
);

export const Trailer = (plan: Plan) => (
  <AbsoluteFill style={{ backgroundColor: plan.colors.primary }}>
    {plan.shots.map((shot) => (
      <Sequence key={shot.from} from={shot.from} durationInFrames={shot.frames}>
        <Card shot={shot} plan={plan} />
        {plan.audio ? <Audio src={staticFile(plan.audio.whoosh)} volume={0.6} /> : null}
      </Sequence>
    ))}
    <SearchBar plan={plan} />
    {plan.audio ? <Audio src={staticFile(plan.audio.voice)} /> : null}
  </AbsoluteFill>
);
