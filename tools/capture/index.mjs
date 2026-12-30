// `node tools/capture <pr> [--scenario name ...]`: build the PR, open it in its own Studio,
// capture every scenario through Studio's MCP server, post the table and images on the PR.
import fs from "node:fs";
import path from "node:path";
import { parse } from "./args.mjs";
import { build, launch, lock, sh, stop } from "./build.mjs";
import { connect } from "./mcp.mjs";
import { comment, post, upload } from "./report.mjs";
import { capture } from "./run.mjs";
import { load } from "./scenarios.mjs";

async function main(o) {
	const data = load(o.scenarios); // a bad scenario fails before anything is built
	const release = lock(o.lock);
	let exe = null;
	let studio = null;
	try {
		console.log(`building PR #${o.pr} in ${o.worktree}`);
		build(o);
		const head = sh("git", ["rev-parse", `refs/capture/pr-${o.pr}`]).trim();
		fs.rmSync(o.out, { recursive: true, force: true });
		exe = launch(o);
		studio = await connect({ command: "cmd.exe", args: ["/c", o.mcpBat] });
		console.log(`studio ${await studio.select(path.basename(o.rbxl))} has ${o.rbxl}`);
		const rows = await capture(studio, data, o.out);
		for (const r of rows) console.log(`${r.ok ? "pass" : "FAIL"} ${r.scenario} ${r.device} ${r.errors.join("; ")}`);
		if (o.post) {
			const sha = upload(o.out, o.pr);
			const raw = (f) => `https://raw.githubusercontent.com/${o.repo}/${sha}/${encodeURIComponent(f)}`;
			post(o.repo, o.pr, comment(o.pr, head, rows, raw), path.join(o.work, `comment-${o.pr}.md`));
			console.log(`posted on https://github.com/${o.repo}/pull/${o.pr} (images on captures/pr-${o.pr})`);
		}
		return rows.every((r) => r.ok) ? 0 : 1;
	} finally {
		const tidy = (what, fn) => Promise.resolve().then(fn).catch((e) => console.error(`${what}: ${e.message}`));
		await tidy("closing MCP", () => studio?.close());
		await tidy("stopping Studio", () => exe && stop(o, exe));
		if (!o.keep) await tidy("removing worktree", () => sh("git", ["worktree", "remove", "--force", o.worktree]));
		release();
	}
}

try {
	process.exitCode = await main(parse(process.argv.slice(2)));
} catch (e) {
	console.error(e.message);
	process.exitCode = 2;
}
