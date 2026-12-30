import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { test } from "node:test";
import { build, launch, lock, stop } from "../build.mjs";

const tmp = () => fs.mkdtempSync(path.join(os.tmpdir(), "capture-"));
const recorder = () => {
	const calls = [];
	const run = (cmd, args, opts) => calls.push([cmd, ...args, opts?.cwd ?? ""].join(" "));
	return { calls, run };
};

test("one capture at a time; a dead holder's lock is taken over", () => {
	const file = path.join(tmp(), "capture.lock");
	const release = lock(file, 11, () => false);
	assert.throws(() => lock(file, 12, () => true), /capture 11 is still running/);
	lock(file, 13, () => false);
	assert.equal(fs.readFileSync(file, "utf8"), "13");
	release();
	assert.equal(fs.existsSync(file), false);
});

test("build: a fresh crlf-free worktree of the PR head, vendor copied, factory then rojo", () => {
	const dir = tmp();
	const vendor = path.join(dir, "v");
	fs.mkdirSync(vendor);
	fs.writeFileSync(path.join(vendor, "x.luau"), "--");
	const o = { pr: 5, worktree: path.join(dir, "pr-5"), rbxl: path.join(dir, "pr-5.rbxl"), vendor };
	const { calls, run } = recorder();
	build(o, run);
	assert.equal(fs.readFileSync(path.join(o.worktree, "vendor", "x.luau"), "utf8"), "--");
	assert.deepEqual(calls, [
		`git -c core.autocrlf=false worktree remove --force ${o.worktree} `,
		"git -c core.autocrlf=false worktree prune ",
		"git -c core.autocrlf=false fetch origin +refs/pull/5/head:refs/capture/pr-5 ",
		`git -c core.autocrlf=false worktree add --detach ${o.worktree} refs/capture/pr-5 `,
		`lune run tools/factory new simulator games/kite-rush/spec.yaml ${o.worktree}`,
		`rojo build games/kite-rush/default.project.json -o ${o.rbxl} ${o.worktree}`,
	]);
	assert.throws(() => build({ ...o, vendor: path.join(dir, "none") }, run), /no vendor folder/);
});

test("launch maximises the exe from studio-exe.txt; stop matches only this place's command line", () => {
	const dir = tmp();
	const exe = path.join(dir, "RobloxStudioBeta.exe");
	fs.writeFileSync(exe, "");
	fs.writeFileSync(path.join(dir, "studio-exe.txt"), `${exe}\r\n`);
	const o = { studioExeFile: path.join(dir, "studio-exe.txt"), rbxl: "C:\\T\\it's\\pr-5.rbxl" };
	const { calls, run } = recorder();
	assert.equal(launch(o, run), exe);
	assert.match(calls[0], /-WindowStyle Maximized/);
	assert.ok(calls[0].includes(`-ArgumentList '"C:\\T\\it''s\\pr-5.rbxl"'`));
	stop(o, exe, run);
	assert.ok(calls[1].includes("-Filter 'Name=''RobloxStudioBeta.exe'''"));
	assert.ok(calls[1].includes(".Contains('C:\\T\\it''s\\pr-5.rbxl')"));
	fs.writeFileSync(o.studioExeFile, path.join(dir, "gone.exe"));
	assert.throws(() => launch(o, run), /Studio not found/);
});
