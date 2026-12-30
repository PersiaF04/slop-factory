import assert from "node:assert/strict";
import { test } from "node:test";
import { check, load, result, wrap } from "../scenarios.mjs";

const devices = { phone: { name: "P" }, desktop: { name: "D" } };

test("every shipped scenario loads; --scenario picks by name", () => {
	const all = load();
	assert.ok(all.scenarios.length >= 10);
	for (const id of ["hub-idle", "mg-defence", "mg-race", "mg-dive", "mg-rings", "mg-tangle", "mg-gust", "mg-obby", "mg-raid", "atlas-map"])
		assert.ok(all.scenarios.some((s) => s.name === id), id);
	assert.deepEqual(load(["mg-race"]).scenarios.map((s) => s.name), ["mg-race"]);
	assert.throws(() => load(["nope"]), /no scenario nope/);
	assert.match(all.prelude, /local function go/);
});

test("check fills defaults: every device, the scenario wait, Client datamodel, joined lines", () => {
	const s = check({ wait: 3, setup: [{ luau: ["a", "b"] }], assert: [{ datamodel: "Server", luau: "c" }] }, "x.json", devices);
	assert.equal(s.name, "x");
	assert.deepEqual(s.shots, [{ device: "phone", wait: 3, camera: null }, { device: "desktop", wait: 3, camera: null }]);
	assert.deepEqual(s.setup[0], { name: "x.json: setup[0]", datamodel: "Client", luau: "a\nb" });
	assert.equal(s.asserts[0].name, "assert 1");
});

test("check names the file and field that is wrong", () => {
	assert.throws(() => check({ shots: [{ device: "tv" }] }, "x.json", devices), /x.json: shots\[0\] has unknown device tv/);
	assert.throws(() => check({ shots: [{ device: "phone", camera: { at: [1] } }] }, "x.json", devices), /camera needs at and look/);
	assert.throws(() => check({ setup: [{}] }, "x.json", devices), /setup\[0\]: luau missing/);
	assert.throws(() => check({ setup: [{ luau: "", datamodel: "Plugin" }] }, "x.json", devices), /datamodel must be/);
});

test("wrap marks one result; result reads it raw, JSON-escaped, or reports what came back", () => {
	const code = wrap("-- lib", "return false, 'no'");
	assert.ok(code.includes("-- lib\nreturn false, 'no'\nend)"));
	assert.deepEqual(result('out CAPTURE_RESULT{"ok":true,"why":""}CAPTURE_END'), { ok: true, why: "" });
	assert.deepEqual(result('"CAPTURE_RESULT{\\"ok\\":false,\\"why\\":\\"closed\\"}CAPTURE_END"'), { ok: false, why: "closed" });
	assert.match(result("Error: Client datamodel not running").why, /no CAPTURE_RESULT in reply: Error: Client/);
});
