// `node tools/capture <pr> [--scenario name ...] [--vendor dir] [--repo owner/name] [--no-post] [--keep]`.
import path from "node:path";

export const USAGE =
	"usage: node tools/capture <pr> [--scenario name ...] [--vendor dir] [--repo owner/name] [--no-post] [--keep]";

// The capture's options from argv (after `node tools/capture`) and the environment; throws USAGE on bad input.
export function parse(argv, env = process.env) {
	const temp = env.TEMP || env.TMPDIR || "/tmp";
	const opts = { scenarios: [], post: true, keep: false, repo: "PersiaF04/slop-factory", vendor: null };
	for (let i = 0; i < argv.length; i++) {
		const a = argv[i];
		const value = () => {
			const v = argv[++i];
			if (v === undefined || v.startsWith("--")) throw new Error(`${a} needs a value\n${USAGE}`);
			return v;
		};
		if (a === "--scenario") opts.scenarios.push(value());
		else if (a === "--vendor") opts.vendor = value();
		else if (a === "--repo") opts.repo = value();
		else if (a === "--no-post") opts.post = false;
		else if (a === "--keep") opts.keep = true;
		else if (/^\d+$/.test(a) && opts.pr === undefined) opts.pr = Number(a);
		else throw new Error(`unexpected argument ${a}\n${USAGE}`);
	}
	if (!opts.pr) throw new Error(USAGE);
	if (!/^[\w.-]+\/[\w.-]+$/.test(opts.repo)) throw new Error(`--repo must be owner/name\n${USAGE}`);
	const work = path.join(temp, "slop-capture");
	return {
		...opts,
		vendor: opts.vendor || env.CAPTURE_VENDOR || null,
		work,
		worktree: path.join(work, `pr-${opts.pr}`),
		rbxl: path.join(work, `pr-${opts.pr}.rbxl`),
		lock: path.join(work, "capture.lock"),
		studioExeFile: path.join(temp, "studio-exe.txt"),
		mcpBat: path.join(env.LOCALAPPDATA || temp, "Roblox", "mcp.bat"),
		out: path.join("captures", `pr-${opts.pr}`),
	};
}
