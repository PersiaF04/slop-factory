// Scenarios are data (scenarios/*.json): setup Luau, shots per device, and assertions returning
// (ok, err). scenarios/_lib.luau is prepended to every snippet; devices.json names the devices.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const MODELS = ["Edit", "Client", "Server"];
const lines = (v) => (Array.isArray(v) ? v.join("\n") : v);

function step(s, where) {
	if (typeof s.luau !== "string" && !Array.isArray(s.luau)) throw new Error(`${where}: luau missing`);
	const datamodel = s.datamodel || "Client";
	if (!MODELS.includes(datamodel)) throw new Error(`${where}: datamodel must be ${MODELS.join("/")}`);
	return { name: s.name || where, datamodel, luau: lines(s.luau) };
}

// One scenario file's contents, checked: throws naming the file and field that is wrong.
export function check(raw, file, devices) {
	const name = path.basename(file).replace(/\.json$/, "");
	const shots = (raw.shots || Object.keys(devices).map((device) => ({ device }))).map((shot, i) => {
		if (!devices[shot.device]) throw new Error(`${file}: shots[${i}] has unknown device ${shot.device}`);
		if (shot.camera && !(shot.camera.at?.length === 3 && shot.camera.look?.length === 3))
			throw new Error(`${file}: shots[${i}].camera needs at and look as [x, y, z]`);
		return { device: shot.device, wait: shot.wait ?? raw.wait ?? 2, camera: shot.camera || null };
	});
	return {
		name,
		title: raw.title || name,
		setup: (raw.setup || []).map((s, i) => step(s, `${file}: setup[${i}]`)),
		shots,
		asserts: (raw.assert || []).map((s, i) => step({ name: s.name || `assert ${i + 1}`, ...s }, file)),
	};
}

// Every scenario in `dir` (sorted), or only `only` by name; plus devices.json and the Luau prelude.
export function load(only = [], dir = path.join(HERE, "scenarios")) {
	const devices = JSON.parse(fs.readFileSync(path.join(HERE, "devices.json"), "utf8"));
	const list = devices.list;
	const files = fs.readdirSync(dir).filter((f) => f.endsWith(".json")).sort();
	const all = files.map((f) => check(JSON.parse(fs.readFileSync(path.join(dir, f), "utf8")), f, list));
	const missing = only.filter((n) => !all.some((s) => s.name === n));
	if (missing.length) throw new Error(`no scenario ${missing.join(", ")} (have ${all.map((s) => s.name).join(", ")})`);
	const prelude = fs.readFileSync(path.join(dir, "_lib.luau"), "utf8");
	return { devices, prelude, scenarios: only.length ? all.filter((s) => only.includes(s.name)) : all };
}

export const MARK = "CAPTURE_RESULT";
export const END = "CAPTURE_END";

// A snippet wrapped so it always answers one marked JSON line: ok=false on a thrown error or a
// `return false, why`; nothing returned counts as ok.
export function wrap(prelude, luau) {
	return [
		"local HttpService = game:GetService(\"HttpService\")",
		"local ran, ok, why = pcall(function()",
		prelude,
		luau,
		"end)",
		"local out = HttpService:JSONEncode({ ok = ran and ok ~= false, why = tostring(if ran then why or \"\" else ok) })",
		`print("${MARK}" .. out .. "${END}")`,
		`return "${MARK}" .. out .. "${END}"`,
	].join("\n");
}

// The last marked result in a tool's text (raw or JSON-escaped), or a failure saying none came back.
export function result(text) {
	const all = [...String(text).matchAll(new RegExp(`${MARK}(.*?)${END}`, "gs"))];
	if (!all.length) return { ok: false, why: `no ${MARK} in reply: ${String(text).slice(0, 200)}` };
	const body = all[all.length - 1][1];
	for (const s of [body, body.replace(/\\"/g, '"').replace(/\\\\/g, "\\")]) {
		try {
			const r = JSON.parse(s);
			return { ok: r.ok === true, why: r.why || "" };
		} catch {}
	}
	return { ok: false, why: `unreadable result ${body.slice(0, 200)}` };
}
