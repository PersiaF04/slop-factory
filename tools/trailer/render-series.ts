// npm run render:series -- <clips dir> <out dir> [--dry-run] [remotion flags] (#330): renders every plan the series
// CLI listed in <clips dir>/index.json to <out dir>/<id>.mp4, the file names the export manifests
// and `post` expect. A video newer than its plan is up to date and skipped. --dry-run only prints.
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, statSync } from "node:fs";
import { resolve } from "node:path";

type Job = { id: string; props: string; out: string; fresh: boolean };

export function plan(clipsDir: string, outDir: string): Job[] {
  const index: { id: string }[] = JSON.parse(readFileSync(`${clipsDir}/index.json`, "utf8"));
  return index.map(({ id }) => {
    const props = resolve(clipsDir, `${id}.json`);
    const out = resolve(outDir, `${id}.mp4`);
    if (!existsSync(props)) throw new Error(`index.json names ${id} but ${props} is missing`);
    const fresh = existsSync(out) && statSync(out).mtimeMs >= statSync(props).mtimeMs;
    return { id, props, out, fresh };
  });
}

const [clipsDir, outDir] = process.argv.slice(2).filter((arg) => !arg.startsWith("--"));
if (!clipsDir || !outDir) {
  console.log("usage: npm run render:series -- <clips dir> <out dir> [--dry-run]");
  process.exit(2);
}
const dryRun = process.argv.includes("--dry-run");
// Any other flag (e.g. --browser-executable=...) goes through to every remotion render.
const extra = process.argv.slice(2).filter((arg) => arg.startsWith("--") && arg !== "--dry-run");
let jobs: Job[];
try {
  jobs = plan(clipsDir, outDir);
} catch (error) {
  console.log((error as Error).message);
  process.exit(1);
}
mkdirSync(outDir, { recursive: true });
let rendered = 0;
for (const job of jobs) {
  if (job.fresh) {
    console.log(`up to date ${job.id}.mp4`);
    continue;
  }
  console.log(`render ${job.id}.mp4`);
  rendered += 1;
  if (dryRun) continue;
  const args = ["remotion", "render", "src/index.ts", "Trailer", job.out, `--props=${job.props}`, ...extra];
  const run = spawnSync("npx", args, { cwd: import.meta.dirname, stdio: "inherit" });
  if (run.status !== 0) process.exit(run.status ?? 1);
}
console.log(`${rendered} rendered, ${jobs.length - rendered} up to date in ${outDir}`);
