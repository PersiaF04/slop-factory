// A fake Studio MCP server speaking raw newline-delimited JSON-RPC on stdio, so the client's
// framing is tested against bytes the SDK did not write. Logs every tools/call to stderr.
import readline from "node:readline";

const PNG = Buffer.from("89504e470d0a1a0a", "hex").toString("base64");
const TOOLS = [
	{ name: "list_roblox_studios", inputSchema: { type: "object", properties: {} } },
	{
		name: "execute_luau",
		inputSchema: {
			type: "object",
			properties: { code: { type: "string" }, datamodel_type: { enum: ["edit", "client", "server"] }, studio_id: {} },
			required: ["code", "datamodel_type"],
		},
	},
	{ name: "screen_capture", inputSchema: { type: "object", properties: { studio_id: {} } } },
	{ name: "start_stop_play", inputSchema: { type: "object", properties: { mode: { enum: ["start_play", "stop"] } } } },
];
const reply = (id, result) => process.stdout.write(`${JSON.stringify({ jsonrpc: "2.0", id, result })}\n`);
const content = (t) => ({ content: [{ type: "text", text: t }] });

readline.createInterface({ input: process.stdin }).on("line", (line) => {
	const m = JSON.parse(line);
	if (m.method === "initialize")
		reply(m.id, { protocolVersion: m.params.protocolVersion, capabilities: { tools: {} }, serverInfo: { name: "fake", version: "0" } });
	else if (m.method === "tools/list") reply(m.id, { tools: TOOLS });
	else if (m.method === "tools/call") {
		process.stderr.write(`${JSON.stringify(m.params)}\n`);
		const { name, arguments: a } = m.params;
		if (name === "list_roblox_studios")
			reply(m.id, content(JSON.stringify([{ studio_id: "s1", file: "other.rbxl" }, { studio_id: "s2", file: "C:\\T\\pr-7.rbxl" }])));
		else if (name === "execute_luau") reply(m.id, content(`ran ${a.datamodel_type} ${a.studio_id}: ${a.code}`));
		else if (name === "screen_capture") reply(m.id, { content: [{ type: "image", data: PNG, mimeType: "image/png" }] });
		else reply(m.id, { ...content(`play ${a.mode}`), isError: a.mode === undefined });
	} else if (m.id !== undefined) process.stdout.write(`${JSON.stringify({ jsonrpc: "2.0", id: m.id, error: { code: -32601, message: "no" } })}\n`);
});
