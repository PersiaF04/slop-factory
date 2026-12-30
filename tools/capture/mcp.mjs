// The Studio MCP client: the SDK's stdio transport to Studio's built-in server (`cmd.exe /c mcp.bat`).
// Tool argument names are read from tools/list at runtime and fitted from a few aliases, never assumed.
import { spawnSync } from "node:child_process";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";

export const TOOLS = {
	list: ["list_roblox_studios"],
	select: ["set_active_studio", "select_studio"],
	play: ["start_stop_play"],
	exec: ["execute_luau", "run_code"],
	shot: ["screen_capture"],
	console: ["get_console_output", "console_output"],
};
export const ALIASES = {
	studio: ["studio_id", "studioId", "studio"],
	code: ["code", "luau", "source", "script"],
	datamodel: ["datamodel_type", "datamodel", "data_model", "context"],
};

// `wanted` ({ code, datamodel, studio, ... }) as arguments the tool's input schema accepts: enums
// match case-insensitively, unknown wants are dropped, a required field nobody filled throws.
export function fit(tool, wanted) {
	const props = tool.inputSchema?.properties || {};
	const args = {};
	for (const [key, value] of Object.entries(wanted)) {
		const name = (ALIASES[key] || [key]).find((n) => n in props);
		if (value === undefined || !name) continue;
		const e = props[name].enum;
		args[name] = e ? (e.find((x) => String(x).toLowerCase() === String(value).toLowerCase()) ?? value) : value;
	}
	for (const [name, p] of Object.entries(props)) {
		if (name in args || !("play" in wanted)) continue; // start_stop_play: a start/stop enum or a boolean
		const on = wanted.play;
		if (p.enum) args[name] = p.enum.find((x) => (on ? /start|play|run/i : /stop|edit|end/i).test(String(x)));
		else if (p.type === "boolean") args[name] = on;
		if (args[name] === undefined) delete args[name];
	}
	const missing = (tool.inputSchema?.required || []).filter((r) => !(r in args));
	if (missing.length) throw new Error(`${tool.name} needs ${missing.join(", ")}: ${JSON.stringify(tool.inputSchema)}`);
	return args;
}

// The id of the studio whose listing mentions `file`, from list_roblox_studios' text (JSON or lines).
export function findStudio(text, file) {
	let data = null;
	try {
		data = JSON.parse(text);
	} catch {}
	const hits = [];
	const walk = (v) => {
		if (Array.isArray(v)) return v.forEach(walk);
		if (!v || typeof v !== "object") return;
		if (Object.values(v).some((x) => typeof x === "string" && x.includes(file))) hits.push(v);
		else Object.values(v).forEach(walk);
	};
	walk(data);
	if (hits.length) {
		const key = Object.keys(hits[0]).find((k) => /^(studio_?id|id)$/i.test(k));
		return key ? String(hits[0][key]) : null;
	}
	const line = String(text).split(/\r?\n/).find((l) => l.includes(file));
	return line?.match(/\b(?:studio_?id|id)\W+([\w-]+)/i)?.[1] ?? null;
}

export const text = (res) => (res.content || []).filter((c) => c.type === "text").map((c) => c.text).join("\n");

export class Studio {
	constructor(client, tools, timeout = 180000, transport = null) {
		this.client = client;
		this.transport = transport;
		this.timeout = timeout;
		this.tools = Object.fromEntries(tools.map((t) => [t.name, t]));
		this.studio = undefined;
	}
	tool(kind) {
		const name = TOOLS[kind].find((n) => this.tools[n]);
		if (!name) throw new Error(`Studio MCP has no ${TOOLS[kind].join("/")} (has ${Object.keys(this.tools).join(", ")})`);
		return this.tools[name];
	}
	has(kind) {
		return TOOLS[kind].some((n) => this.tools[n]);
	}
	async call(kind, wanted = {}) {
		const tool = this.tool(kind);
		const args = fit(tool, { studio: this.studio, ...wanted });
		const res = await this.client.callTool({ name: tool.name, arguments: args }, undefined, { timeout: this.timeout });
		if (res.isError) throw new Error(`${tool.name}: ${text(res).slice(0, 500)}`);
		return res;
	}
	// Waits for the Studio window that opened `file` to register, then targets it on every call.
	async select(file, { tries = 60, sleep = (ms) => new Promise((r) => setTimeout(r, ms)) } = {}) {
		for (let i = 0; i < tries; i++) {
			const id = findStudio(text(await this.call("list")), file);
			if (id) {
				this.studio = id;
				if (this.has("select")) await this.call("select");
				return id;
			}
			await sleep(3000);
		}
		throw new Error(`no Studio window with ${file} registered with the MCP server`);
	}
	exec(datamodel, code) {
		return this.call("exec", { datamodel, code }).then(text);
	}
	play(on) {
		return this.call("play", { play: on });
	}
	console() {
		return this.call("console").then(text);
	}
	// Ends the session and, on Windows, the whole mcp.bat process tree it started.
	async close() {
		const pid = this.transport?.pid;
		if (pid && process.platform === "win32") spawnSync("taskkill", ["/PID", String(pid), "/T", "/F"], { stdio: "ignore" });
		await this.client.close();
	}
	async capture() {
		const img = ((await this.call("shot")).content || []).find((c) => c.type === "image");
		if (!img) throw new Error("screen_capture returned no image");
		return Buffer.from(img.data, "base64");
	}
}

export async function connect({ command, args, env }) {
	const client = new Client({ name: "slop-capture", version: "1.0.0" });
	const transport = new StdioClientTransport({ command, args, env, stderr: "ignore" });
	await client.connect(transport);
	return new Studio(client, (await client.listTools()).tools, 180000, transport);
}
