// Runs scenarios against one Studio session (mcp.mjs Studio, or a fake): Play on, then per
// scenario its setup, a shot per device (device, optional camera, wait, capture) and its
// assertions, with the console lines it added. Writes PNGs, sheet.png and console-errors.txt.
import fs from "node:fs";
import path from "node:path";
import { consoleErrors } from "./report.mjs";
import { result, wrap } from "./scenarios.mjs";
import { blank, sheet } from "./sheet.mjs";

const pause = (s) => new Promise((r) => setTimeout(r, s * 1000));

export async function capture(studio, { devices, prelude, scenarios }, out, { sleep = pause, tries = 20 } = {}) {
	fs.mkdirSync(out, { recursive: true });
	const luau = async (datamodel, code) => {
		try {
			return result(await studio.exec(datamodel, wrap(prelude, code)));
		} catch (e) {
			return { ok: false, why: e.message };
		}
	};
	const logged = async () => (studio.has("console") ? (await studio.console()).split(/\r?\n/) : []);
	const rows = [];
	const allErrors = [];
	await studio.play(true);
	try {
		let ready = { ok: false, why: "never tried" };
		for (let i = 0; i < tries && !ready.ok; i++) {
			ready = await luau("Client", 'if not waitFor(root, 30) then return false, "no character" end');
			if (!ready.ok) await sleep(3);
		}
		if (!ready.ok) throw new Error(`play never got a character: ${ready.why}`);
		for (const s of scenarios) {
			const from = (await logged()).length;
			const failed = [];
			for (const step of s.setup) {
				const r = await luau(step.datamodel, step.luau);
				if (!r.ok) failed.push(`setup ${step.name}: ${r.why}`);
			}
			const shots = [];
			for (const shot of s.shots) {
				const errors = [];
				const device = devices.list[shot.device];
				const set = await luau(devices.datamodel, `local DEVICE = ${JSON.stringify(device.name)}\n${[devices.luau].flat().join("\n")}`);
				if (!set.ok) errors.push(`device ${device.name}: ${set.why}`);
				const cam = shot.camera;
				if (cam) {
					const v = (p) => `Vector3.new(${p.join(", ")})`;
					const r = await luau("Client", `local c = workspace.CurrentCamera\nc.CameraType = Enum.CameraType.Scriptable\nc.CFrame = CFrame.lookAt(${v(cam.at)}, ${v(cam.look)})`);
					if (!r.ok) errors.push(`camera: ${r.why}`);
				}
				await sleep(shot.wait);
				const file = `${s.name}-${shot.device}.png`;
				let png = null;
				try {
					png = await studio.capture();
					fs.writeFileSync(path.join(out, file), png);
					if (blank(png)) errors.push("blank capture (one solid colour)");
				} catch (e) {
					errors.push(`capture: ${e.message}`);
				}
				if (cam) await luau("Client", "workspace.CurrentCamera.CameraType = Enum.CameraType.Custom");
				shots.push({ device: shot.device, file: png ? file : null, png, errors });
			}
			for (const a of s.asserts) {
				const r = await luau(a.datamodel, a.luau);
				if (!r.ok) failed.push(`${a.name}: ${r.why}`);
			}
			const errs = consoleErrors((await logged()).slice(from).join("\n"));
			allErrors.push(...errs.map((e) => `[${s.name}] ${e}`));
			if (errs.length) failed.push(`${errs.length} console error(s): ${errs[0]}`);
			for (const shot of shots) {
				const errors = [...failed, ...shot.errors];
				rows.push({ scenario: s.name, device: shot.device, file: shot.file, png: shot.png, ok: !errors.length, errors });
			}
		}
	} finally {
		await studio.play(false).catch(() => {});
	}
	const cols = Math.max(1, ...scenarios.map((s) => s.shots.length));
	fs.writeFileSync(path.join(out, "sheet.png"), sheet(rows, cols));
	fs.writeFileSync(path.join(out, "console-errors.txt"), `${allErrors.join("\n")}\n`);
	return rows.map(({ png, ...r }) => r);
}
