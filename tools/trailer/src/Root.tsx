import { Composition } from "remotion";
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

export const Root = () => (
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
);
