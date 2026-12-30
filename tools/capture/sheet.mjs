// The contact sheet: every shot scaled into a grid of equal cells (one row per scenario, one
// column per device), each framed green on pass, red on fail. Also spots blank captures.
import { PNG } from "pngjs";

export const CELL = { w: 480, h: 270, pad: 12, border: 4 };
const GREEN = [46, 160, 67];
const RED = [218, 54, 51];

// Where each shot goes: rows of `cols`, each image scaled to fit its cell keeping aspect, centred.
export function layout(sizes, cols, cell = CELL) {
	const step = { x: cell.w + cell.pad, y: cell.h + cell.pad };
	const rows = Math.max(1, Math.ceil(sizes.length / cols));
	const places = sizes.map(({ w, h }, i) => {
		const k = Math.min(cell.w / w, cell.h / h);
		const sw = Math.max(1, Math.round(w * k));
		const sh = Math.max(1, Math.round(h * k));
		const cx = cell.pad + (i % cols) * step.x;
		const cy = cell.pad + Math.floor(i / cols) * step.y;
		return { cx, cy, x: cx + Math.floor((cell.w - sw) / 2), y: cy + Math.floor((cell.h - sh) / 2), w: sw, h: sh };
	});
	return { width: cell.pad + cols * step.x, height: cell.pad + rows * step.y, places };
}

// True when every pixel matches the first: Studio's known solid (often magenta) capture.
export function blank(buffer) {
	const { data } = PNG.sync.read(buffer);
	for (let i = 4; i < data.length; i += 4)
		if (data[i] !== data[0] || data[i + 1] !== data[1] || data[i + 2] !== data[2]) return false;
	return true;
}

// shots: [{ png: Buffer | null, ok: boolean }] -> the sheet as a PNG buffer.
export function sheet(shots, cols, cell = CELL) {
	const images = shots.map((s) => (s.png ? PNG.sync.read(s.png) : new PNG({ width: 16, height: 9 })));
	const { width, height, places } = layout(images.map((p) => ({ w: p.width, h: p.height })), cols, cell);
	const out = new PNG({ width, height });
	out.data.fill(255);
	const put = (x, y, rgb) => {
		const o = (y * width + x) * 4;
		[out.data[o], out.data[o + 1], out.data[o + 2], out.data[o + 3]] = [...rgb, 255];
	};
	places.forEach((p, i) => {
		const b = cell.border;
		for (let y = p.cy - b; y < p.cy + cell.h + b; y++)
			for (let x = p.cx - b; x < p.cx + cell.w + b; x++)
				if (x >= 0 && y >= 0 && x < width && y < height) put(x, y, shots[i].ok ? GREEN : RED);
		const src = images[i];
		for (let y = 0; y < p.h; y++)
			for (let x = 0; x < p.w; x++) {
				const s = (Math.floor((y * src.height) / p.h) * src.width + Math.floor((x * src.width) / p.w)) * 4;
				put(p.x + x, p.y + y, [src.data[s], src.data[s + 1], src.data[s + 2]]);
			}
	});
	return PNG.sync.write(out);
}
