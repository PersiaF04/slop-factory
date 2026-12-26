import { Composition, Still } from "remotion";
import { Skit, type SkitPlan } from "./Skit";
import { Thumbnail, type Thumb } from "./Thumbnail";
import { Trailer, type Plan } from "./Trailer";

// Size, frame rate and length come from the plan passed with --props.
const fallback: Plan = {
  fps: 30,
  width: 1080,
  height: 1920,
  durationInFrames: 90,
  title: "Trailer",
  colors: { primary: "#4dabf7", accent: "#ffd43b" },
  search: 'Search "Trailer" on Roblox',
  shots: [{ kind: "title", from: 0, frames: 90, text: "Trailer" }],
};

// A one-shot stand-in; `lune run tools/skit edit` passes the real plan with --props.
const skit: SkitPlan = {
  ...fallback,
  captions: { color: "#ffffff", background: "#101418" },
  card: { title: "Skit" },
  shots: [{ from: 0, frames: 90, clip: "gameplay.mp4", beat: "card", captions: [] }],
};

const thumb: Thumb = {
  file: "thumb-1.png",
  capture: "capture-1.png",
  title: "Thumbnail",
  colors: { primary: "#4dabf7", accent: "#ffd43b" },
};

export const Root = () => (
  <>
    <Composition
      id="Trailer"
      component={Trailer}
      defaultProps={fallback}
      calculateMetadata={({ props }) => ({
        fps: props.fps,
        width: props.width,
        height: props.height,
        durationInFrames: props.durationInFrames,
      })}
    />
    <Composition
      id="Skit"
      component={Skit}
      defaultProps={skit}
      calculateMetadata={({ props }) => ({
        fps: props.fps,
        width: props.width,
        height: props.height,
        durationInFrames: props.durationInFrames,
      })}
    />
    {/* Roblox experience thumbnails are 16:9; 1920x1080 is the recommended size. */}
    <Still id="Thumbnail" component={Thumbnail} defaultProps={thumb} width={1920} height={1080} />
  </>
);
