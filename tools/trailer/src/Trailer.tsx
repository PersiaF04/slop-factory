import { AbsoluteFill, Audio, Freeze, interpolate, OffthreadVideo, Sequence, spring, staticFile } from "remotion";
import { useCurrentFrame, useVideoConfig } from "remotion";
import zones from "./safe.json";

type Zone = { top: number; bottom: number; left: number; right: number };
const platforms: Zone[] = [zones.tiktok, zones.reels, zones.shorts];
// The area no platform's UI covers: the widest inset of each side.
const side = (key: keyof Zone) => Math.max(...platforms.map((zone) => zone[key]));
export const SAFE: Zone = { top: side("top"), bottom: side("bottom"), left: side("left"), right: side("right") };

// `start`: seconds into the capture the shot begins (A/B opening-frame variants).
// `beat`: comic timing (tools/trailer/clips.luau): zoom-punch, silence, freeze, scratch or slow-mo.
export type Shot = { kind: string; from: number; frames: number; text: string; clip?: string; start?: number; beat?: string };
export type Plan = {
  fps: number;
  width: number;
  height: number;
  durationInFrames: number;
  title: string;
  colors: { primary: string; accent: string };
  // The exact-title search line burned over every shot (e.g. 'Search "Kite Rush" on Roblox').
  search: string;
  // "Ad" on a paid series (Plan.ad), drawn in the top-left of every frame.
  ad?: string;
  // Caption colours from plan.luau (contrast-checked against each other).
  captions?: { color: string; background: string };
  shots: Shot[];
  // Captured gameplay per clip slot, as files under public/ (e.g. { "hook-1": "hook-1.mp4" }).
  clips?: Record<string, string>;
  // ElevenLabs voice-over and transition SFX under public/, written by `lune run tools/trailer`.
  audio?: { voice: string; whoosh: string; scratch?: string; stinger?: string };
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
  // Zoom punch: the payoff slams in at 125% and settles.
  const punch = shot.beat === "zoom-punch" ? interpolate(pop, [0, 1], [1.25, 1]) : 1;
  // Slow-mo impact frame: a white flash over the first frames, footage at a third of the speed.
  const slow = shot.beat === "slow-mo";
  const flash = slow ? interpolate(frame, [0, 6], [0.9, 0], { extrapolateRight: "clamp" }) : 0;
  const video = clip ? (
    <OffthreadVideo
      src={staticFile(clip)}
      startFrom={Math.round((shot.start ?? 0) * fps)}
      playbackRate={slow ? 1 / 3 : 1}
      muted
    />
  ) : null;
  return (
    <AbsoluteFill
      style={{
        background: `linear-gradient(${160 + frame}deg, ${plan.colors.primary}, ${plan.colors.accent})`,
        opacity: fade,
        transform: `scale(${punch})`,
        // Freeze-frame: the picture stops 1 s in and drains of colour under the caption.
        filter: shot.beat === "freeze" && frame >= fps ? "grayscale(0.7)" : undefined,
      }}
    >
      {shot.beat === "freeze" && frame >= fps ? <Freeze frame={fps}>{video}</Freeze> : video}
      {flash > 0 ? <AbsoluteFill style={{ background: "white", opacity: flash }} /> : null}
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
            // Every shot's text is a caption on a solid, contrast-checked plate, even over footage.
            background: plan.captions?.background ?? "rgba(0,0,0,0.75)",
            color: plan.captions?.color ?? "white",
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

// The paid-partnership label: top-left, inside every platform's safe area, on every frame.
const AdBadge = ({ label }: { label: string }) => (
  <AbsoluteFill style={{ justifyContent: "flex-start", alignItems: "flex-start" }}>
    <div
      style={{
        marginTop: SAFE.top + 110,
        marginLeft: SAFE.left + 24,
        padding: "6px 18px",
        borderRadius: 12,
        background: "rgba(0,0,0,0.75)",
        color: "white",
        fontFamily: "sans-serif",
        fontWeight: 800,
        fontSize: 40,
      }}
    >
      {label}
    </div>
  </AbsoluteFill>
);

export const Trailer = (plan: Plan) => (
  <AbsoluteFill style={{ backgroundColor: plan.colors.primary }}>
    {plan.shots.map((shot) => (
      <Sequence key={shot.from} from={shot.from} durationInFrames={shot.frames}>
        <Card shot={shot} plan={plan} />
        {plan.audio && shot.beat === "scratch" && plan.audio.scratch ? (
          <Audio src={staticFile(plan.audio.scratch)} />
        ) : plan.audio && shot.beat === "slow-mo" && plan.audio.stinger ? (
          <Audio src={staticFile(plan.audio.stinger)} />
        ) : plan.audio && shot.beat !== "silence" ? (
          <Audio src={staticFile(plan.audio.whoosh)} volume={0.6} />
        ) : null}
      </Sequence>
    ))}
    <SearchBar plan={plan} />
    {plan.ad ? <AdBadge label={plan.ad} /> : null}
    {plan.audio ? <Audio src={staticFile(plan.audio.voice)} /> : null}
  </AbsoluteFill>
);
