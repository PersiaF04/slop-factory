import assert from "node:assert/strict";
import { test } from "node:test";
import { PNG } from "pngjs";
import { blank, layout, sheet } from "../sheet.mjs";

const png = (w, h, paint) => {
	const p = new PNG({ width: w, height: h });
	for (let i = 0; i < w * h; i++) p.data.set([...paint(i), 255], i * 4);
	return PNG.sync.write(p);
};
const cell = { w: 100, h: 50, pad: 10, border: 2 };

test("layout: rows of cols, aspect kept, centred in the cell", () => {
	const { width, height, places } = layout([{ w: 800, h: 360 }, { w: 1920, h: 1080 }, { w: 360, h: 800 }, { w: 10, h: 10 }], 3, cell);
	assert.equal(width, 10 + 3 * 110);
	assert.equal(height, 10 + 2 * 60);
	assert.deepEqual(places[0], { cx: 10, cy: 10, x: 10, y: 12, w: 100, h: 45 });
	assert.deepEqual(places[1], { cx: 120, cy: 10, x: 125, y: 10, w: 89, h: 50 });
	assert.deepEqual(places[2], { cx: 230, cy: 10, x: 268, y: 10, w: 23, h: 50 });
	assert.deepEqual(places[3], { cx: 10, cy: 70, x: 35, y: 70, w: 50, h: 50 });
});

test("blank spots a single-colour capture", () => {
	assert.equal(blank(png(4, 3, () => [255, 0, 255])), true);
	assert.equal(blank(png(4, 3, (i) => (i === 11 ? [255, 0, 254] : [255, 0, 255]))), false);
});

test("the sheet frames pass green and fail red, and draws a missing shot as a black cell", () => {
	const out = PNG.sync.read(sheet([{ png: png(200, 100, () => [9, 9, 200]), ok: true }, { png: null, ok: false }], 2, cell));
	const at = (x, y) => [...out.data.subarray((y * out.width + x) * 4, (y * out.width + x) * 4 + 3)];
	assert.equal(out.width, 230);
	assert.deepEqual(at(9, 9), [46, 160, 67]);
	assert.deepEqual(at(50, 30), [9, 9, 200]);
	assert.deepEqual(at(119, 9), [218, 54, 51]);
	assert.deepEqual(at(150, 30), [0, 0, 0]);
	assert.deepEqual(at(5, 5), [255, 255, 255]);
});
