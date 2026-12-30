import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { test } from "node:test";
import { PNG } from "pngjs";
import { capture } from "../run.mjs";

const png = (blank) => {
	const p = new PNG({ width: 8, height: 4 });
	p.data.fill(255);
	if (!blank) p.data[0] = 0;
	return PNG.sync.write(p);
};
const reply = (ok, why = "") => `CAPTURE_RESULT${JSON.stringify({ ok, why })}CAPTURE_END`;

// A fake Studio: scripted replies by snippet content, a console that grows during the race scenario.
function fakeStudio() {
	const log = ["boot"];
	const calls = [];
	return {
		calls,
		has: () => true,
		play: async (on) => calls.push(`play ${on}`),
		console: async () => log.join("\n"),
		capture: async () => png(calls.filter((c) => c === "shot").length === 3),
		exec: async (dm, code) => {
			if (code.includes('go("race")')) log.push("Race:4: attempt to index nil");
			if (code.includes("SetDevice")) return reply(!code.includes('"T"'), "no setter");
			calls.push(code.includes("CameraType.Scriptable") ? "camera" : dm);
			if (code.includes("near(")) return reply(false, "90 studs from RacePad");
			return reply(true);
		},
	};
}

test("capture runs setup, a shot per device, assertions and console errors per scenario", async () => {
	const studio = fakeStudio();
	const _cap = studio.capture;
	studio.capture = async () => (studio.calls.push("shot"), _cap());
	const out = fs.mkdtempSync(path.join(os.tmpdir(), "capture-"));
	const data = {
		prelude: "",
		devices: { datamodel: "Edit", luau: "s:SetDevice(DEVICE)", list: { phone: { name: "P" }, tv: { name: "T" } } },
		scenarios: [
			{ name: "hub", setup: [], asserts: [], shots: [{ device: "phone", wait: 0, camera: { at: [0, 1, 2], look: [0, 0, 0] } }, { device: "tv", wait: 0 }] },
			{ name: "race", setup: [{ name: "Go", datamodel: "Client", luau: 'return go("race")' }], asserts: [{ name: "near", datamodel: "Server", luau: 'return near("RacePad", 40)' }], shots: [{ device: "phone", wait: 0 }] },
		],
	};
	const rows = await capture(studio, data, out, { sleep: async () => {} });
	assert.deepEqual(rows.map((r) => [r.scenario, r.device, r.ok, r.errors]), [
		["hub", "phone", true, []],
		["hub", "tv", false, ["device T: no setter"]],
		["race", "phone", false, ["near: 90 studs from RacePad", "1 console error(s): Race:4: attempt to index nil", "blank capture (one solid colour)"]],
	]);
	assert.equal(studio.calls[0], "play true");
	assert.equal(studio.calls.at(-1), "play false");
	assert.ok(studio.calls.includes("camera"));
	assert.deepEqual(fs.readdirSync(out).sort(), ["console-errors.txt", "hub-phone.png", "hub-tv.png", "race-phone.png", "sheet.png"]);
	assert.equal(fs.readFileSync(path.join(out, "console-errors.txt"), "utf8"), "[race] Race:4: attempt to index nil\n");
});

test("capture gives up when play never yields a character, and still stops play", async () => {
	const studio = { has: () => false, calls: [], play: async (on) => studio.calls.push(on), exec: async () => "Client not ready" };
	await assert.rejects(capture(studio, { prelude: "", devices: {}, scenarios: [] }, fs.mkdtempSync(path.join(os.tmpdir(), "c-")), { sleep: async () => {}, tries: 2 }), /never got a character: no CAPTURE_RESULT/);
	assert.deepEqual(studio.calls, [true, false]);
});
