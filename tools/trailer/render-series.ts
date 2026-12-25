// npm run render:series -- <clips dir> <out dir> [--only=<id>] [--force]: renders every plan in
// the clips dir's index.json (written by `lune run tools/trailer/series`) to <out dir>/<id>.mp4,
// the names the export manifests and `post` expect. A clip whose video is not older than its plan
// is skipped; --force re-renders anyway.
// RENDER_SERIES_CMD (a JSON array) replaces the default ["npx", "remotion"], for tests.
import { spawnSync } from "node:child_process";
import { mkdirSync, readFileSync, statSync } from "node:fs";
import { resolve } from "node:path";
import { fileURLToPath } from "node:url";

// Up to date: the video exists and was written at or after its plan.
export function upToDate(plan: string, video: string): boolean {
  try {
    return statSync(video).mtimeMs >= statSync(plan).mtimeMs;
  } catch {
    return false;
  }
}

function main(argv: string[]): number {
  const only = argv.find((a) => a.startsWith("--only="))?.slice("--only=".length);
  const force = argv.includes("--force");
  const [clips, out] = argv.filter((a) => !a.startsWith("--"));
  if (!clips || !out) {
    console.log("usage: npm run render:series -- <clips dir> <out dir> [--only=<id>] [--force]");
    return 2;
  }
  // npm runs scripts in tools/trailer: resolve the folders from where the user ran it.
  const base = process.env.INIT_CWD ?? process.cwd();
  const clipsDir = resolve(base, clips);
  const outDir = resolve(base, out);
  const index: { id: string }[] = JSON.parse(readFileSync(resolve(clipsDir, "index.json"), "utf8"));
  const todo = index.filter((entry) => !only || entry.id === only);
  if (todo.length === 0) {
    console.log(`no clip ${only ?? ""} in ${clipsDir}/index.json`.replace("  ", " "));
    return 1;
  }
  mkdirSync(outDir, { recursive: true });
  const [bin, ...prefix] = process.env.RENDER_SERIES_CMD
    ? (JSON.parse(process.env.RENDER_SERIES_CMD) as string[])
    : ["npx", "remotion"];
  let failed = 0;
  for (const { id } of todo) {
    const plan = resolve(clipsDir, `${id}.json`);
    const video = resolve(outDir, `${id}.mp4`);
    if (!force && upToDate(plan, video)) {
      console.log(`skip ${id}: up to date`);
      continue;
    }
    console.log(`render ${id}`);
    const args = [...prefix, "render", "src/index.ts", "Trailer", video, `--props=${plan}`];
    const result = spawnSync(bin, args, {
      cwd: fileURLToPath(new URL(".", import.meta.url)),
      stdio: "inherit",
    });
    if (result.status !== 0) {
      console.log(`failed ${id}`);
      failed++;
    }
  }
  return failed > 0 ? 1 : 0;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exit(main(process.argv.slice(2)));
}
