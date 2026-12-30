// The PR's place file and its Studio window: a fresh worktree of the PR head, the factory and
// rojo build, one Studio launched maximised on it and stopped by its command line afterwards.
// `sh(cmd, args, opts)` runs a command synchronously and returns stdout (injected in tests).
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

export const sh = (cmd, args, opts = {}) => execFileSync(cmd, args, { encoding: "utf8", stdio: ["ignore", "pipe", "inherit"], ...opts });
const quote = (s) => `'${String(s).replace(/'/g, "''")}'`; // a PowerShell single-quoted string
const ps = (run, script) => run("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", script]);

// Takes the one-capture-at-a-time lock, or throws while a live capture holds it.
export function lock(file, pid = process.pid, alive = isAlive) {
	fs.mkdirSync(path.dirname(file), { recursive: true });
	try {
		fs.writeFileSync(file, String(pid), { flag: "wx" });
	} catch (e) {
		if (e.code !== "EEXIST") throw e;
		const held = Number(fs.readFileSync(file, "utf8"));
		if (alive(held)) throw new Error(`capture ${held} is still running (${file})`);
		fs.writeFileSync(file, String(pid));
	}
	return () => fs.rmSync(file, { force: true });
}
function isAlive(pid) {
	try {
		return process.kill(pid, 0);
	} catch (e) {
		return e.code === "EPERM";
	}
}

// Worktree, vendor, factory, rojo: returns the built place file.
export function build(o, run = sh) {
	const git = (...a) => run("git", ["-c", "core.autocrlf=false", ...a]);
	try {
		git("worktree", "remove", "--force", o.worktree);
	} catch {}
	fs.rmSync(o.worktree, { recursive: true, force: true });
	git("worktree", "prune");
	git("fetch", "origin", `+refs/pull/${o.pr}/head:refs/capture/pr-${o.pr}`);
	git("worktree", "add", "--detach", o.worktree, `refs/capture/pr-${o.pr}`);
	const vendor = path.join(o.worktree, "vendor");
	if (!fs.existsSync(vendor)) {
		const from = o.vendor || path.resolve("vendor");
		if (!fs.existsSync(from)) throw new Error(`no vendor folder at ${from}: pass --vendor or set CAPTURE_VENDOR`);
		fs.cpSync(from, vendor, { recursive: true });
	}
	const opts = { cwd: o.worktree };
	run("lune", ["run", "tools/factory", "new", "simulator", "games/kite-rush/spec.yaml"], opts);
	run("rojo", ["build", "games/kite-rush/default.project.json", "-o", o.rbxl], opts);
	return o.rbxl;
}

export function launch(o, run = sh) {
	const exe = fs.readFileSync(o.studioExeFile, "utf8").trim();
	if (!fs.existsSync(exe)) throw new Error(`Studio not found at ${exe} (from ${o.studioExeFile})`);
	ps(run, `Start-Process -FilePath ${quote(exe)} -ArgumentList ${quote(`"${o.rbxl}"`)} -WindowStyle Maximized`);
	return exe;
}

// Stops only the Studio processes whose command line names this capture's place file.
export function stop(o, exe, run = sh) {
	ps(
		run,
		`Get-CimInstance Win32_Process -Filter ${quote(`Name='${path.win32.basename(exe)}'`)} | ` +
			`Where-Object { $_.CommandLine -and $_.CommandLine.Contains(${quote(o.rbxl)}) } | ` +
			"ForEach-Object { Stop-Process -Id $_.ProcessId -Force }",
	);
}
