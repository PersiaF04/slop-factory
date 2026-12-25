import { AbsoluteFill, Img, staticFile } from "remotion";

// One thumbnail from tools/trailer/thumbnails.luau: a real capture plus the exact game name.
export type Thumb = {
  file: string;
  capture: string;
  title: string;
  colors: { primary: string; accent: string };
};

export const Thumbnail = (thumb: Thumb) => (
  <AbsoluteFill style={{ backgroundColor: thumb.colors.primary }}>
    <Img src={staticFile(thumb.capture)} style={{ width: "100%", height: "100%", objectFit: "cover" }} />
    <AbsoluteFill style={{ justifyContent: "flex-end", alignItems: "flex-start", padding: 64 }}>
      <div
        style={{
          padding: "16px 40px",
          borderRadius: 32,
          background: thumb.colors.accent,
          color: "black",
          fontFamily: "sans-serif",
          fontWeight: 900,
          fontSize: 120,
          boxShadow: "0 10px 0 rgba(0,0,0,0.35)",
        }}
      >
        {thumb.title}
      </div>
    </AbsoluteFill>
  </AbsoluteFill>
);
