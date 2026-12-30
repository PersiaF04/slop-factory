import assert from "node:assert/strict";
import { test } from "node:test";
import { findStudio, fit } from "../mcp.mjs";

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
