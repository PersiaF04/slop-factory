// Studio MCP calls: the tools a capture uses, and their arguments fitted to the schemas the server
// reports in tools/list at runtime from a few aliases, never assumed.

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
