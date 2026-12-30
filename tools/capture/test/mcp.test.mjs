import assert from "node:assert/strict";
import path from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { connect, findStudio, fit } from "../mcp.mjs";

const exec = {
	name: "execute_luau",
	inputSchema: { properties: { script: {}, data_model: { enum: ["Edit", "Client", "Server"] } }, required: ["script"] },
};

test("fit maps wants onto the schema's own names and enum spelling", () => {
	assert.deepEqual(fit(exec, { code: "x", datamodel: "client", studio: "s" }), { script: "x", data_model: "Client" });
	assert.throws(() => fit({ name: "t", inputSchema: { properties: {}, required: ["q"] } }, {}), /t needs q/);
});

test("fit picks start_stop_play's start or stop value, or a boolean", () => {
	const enumTool = { name: "p", inputSchema: { properties: { mode: { enum: ["start_play", "stop"] } } } };
	assert.deepEqual(fit(enumTool, { play: true }), { mode: "start_play" });
	assert.deepEqual(fit(enumTool, { play: false }), { mode: "stop" });
	assert.deepEqual(fit({ name: "p", inputSchema: { properties: { on: { type: "boolean" } } } }, { play: false }), { on: false });
	assert.deepEqual(fit({ name: "p", inputSchema: {} }, { play: true }), {});
});

test("findStudio reads JSON listings at any depth, or plain lines", () => {
	const json = JSON.stringify({ studios: [{ id: 4, place: "a.rbxl" }, { id: 9, place: "D:\\x\\pr-12.rbxl" }] });
	assert.equal(findStudio(json, "pr-12.rbxl"), "9");
	assert.equal(findStudio(json, "pr-1.rbxl"), null);
	assert.equal(findStudio("Studio id: abc-1 file pr-3.rbxl\nid: zz other", "pr-3.rbxl"), "abc-1");
});

test("a session against a fake stdio server selects the PR's studio and fits every call", async () => {
	const fake = path.join(path.dirname(fileURLToPath(import.meta.url)), "fake-studio.mjs");
	const studio = await connect({ command: process.execPath, args: [fake] });
	try {
		assert.equal(await studio.select("pr-7.rbxl"), "s2");
		assert.equal(await studio.exec("Server", "print(1)"), "ran server s2: print(1)");
		assert.deepEqual((await studio.capture()).subarray(0, 4), Buffer.from([0x89, 0x50, 0x4e, 0x47]));
		await studio.play(true);
		await assert.rejects(studio.console(), /no get_console_output\/console_output/);
	} finally {
		await studio.close();
	}
});
