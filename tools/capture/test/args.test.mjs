import assert from "node:assert/strict";
import path from "node:path";
import { test } from "node:test";
import { parse } from "../args.mjs";

const env = { TEMP: "T", LOCALAPPDATA: "L" };

test("a bare PR number captures every scenario and posts", () => {
	const o = parse(["1957"], env);
	assert.equal(o.pr, 1957);
	assert.deepEqual(o.scenarios, []);
	assert.equal(o.post, true);
	assert.equal(o.rbxl, path.join("T", "slop-capture", "pr-1957.rbxl"));
	assert.equal(o.studioExeFile, path.join("T", "studio-exe.txt"));
	assert.equal(o.mcpBat, path.join("L", "Roblox", "mcp.bat"));
	assert.equal(o.out, path.join("captures", "pr-1957"));
});

test("--scenario repeats; flags parse in any order", () => {
	const o = parse(["--scenario", "race", "12", "--scenario", "dive", "--no-post", "--vendor", "V"], env);
	assert.deepEqual(o.scenarios, ["race", "dive"]);
	assert.equal(o.pr, 12);
	assert.equal(o.post, false);
	assert.equal(o.vendor, "V");
});

test("the vendor folder falls back to CAPTURE_VENDOR", () => {
	assert.equal(parse(["3"], { ...env, CAPTURE_VENDOR: "C" }).vendor, "C");
});

test("bad input throws the usage line", () => {
	assert.throws(() => parse([], env), /usage/);
	assert.throws(() => parse(["x"], env), /unexpected argument x/);
	assert.throws(() => parse(["3", "--scenario"], env), /needs a value/);
	assert.throws(() => parse(["3", "--repo", "nope"], env), /owner\/name/);
	assert.throws(() => parse(["3", "4"], env), /unexpected argument 4/);
});
