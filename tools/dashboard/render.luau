--!strict
-- Static HTML for the winners dashboard: one card per game, single column at 390px,
-- a grid on wider screens. No scripts, so nothing (and no credential) runs in the browser.
-- `verdicts` is the optional nightly kill/keep report (tools/analytics), matched by slug;
-- `traces` maps slug to the spec's `market` trace (#294), shown beside the verdict.

local Metrics = require("./metrics")

local Render = {}

local function escape(text: string): string
	return (
		string.gsub(
			text,
			"[&<>\"']",
			{ ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&#39;" }
		)
	)
end

local function percent(value: number?): string
	return if value then string.format("%.1f%%", value * 100) else "–"
end

local function number(value: number?, format: string): string
	return if value then string.format(format, value) else "–"
end

local CSS = [[
body{font-family:system-ui,sans-serif;margin:0;padding:16px;background:#f6f7f9;color:#1e1e1e}
h1{font-size:1.4rem;margin:0 0 4px}p.meta{color:#555;margin:0 0 16px}
main{display:grid;gap:12px;grid-template-columns:repeat(auto-fill,minmax(min(100%,320px),1fr))}
article{background:#fff;border-radius:12px;padding:14px;box-shadow:0 1px 3px #0002}
h2{font-size:1.1rem;margin:0 0 8px;display:flex;justify-content:space-between;gap:8px}
dl{display:grid;grid-template-columns:1fr auto;gap:4px 12px;margin:0}dd{margin:0;font-weight:600}
.hint{font-size:.8rem;padding:2px 8px;border-radius:99px;background:#e9ecef}
table{width:100%;border-collapse:collapse;margin-top:10px;font-size:.9rem}
td,th{text-align:left;padding:2px 4px;overflow-wrap:anywhere}td.n{text-align:right}
.keep{background:#b2f2bb}.kill{background:#ffc9c9}.iterate,.watch{background:#ffec99}
]]

local VERDICTS = { kill = true, iterate = true, keep = true, scale = true }

local function nightly(row: any?): string
	if not row or not VERDICTS[row.verdict] then
		return ""
	end
	return `<dt>Nightly verdict</dt><dd><span class="hint {row.verdict}">{row.verdict}</span></dd>`
		.. `<dt>ARPDAU</dt><dd>{number(row.arpdau, "%.2f")}</dd>`
end

-- The market brief a drafted game was drafted against (#294), to learn if heat predicts winners.
local function market(trace: any?): string
	if not trace then
		return ""
	end
	return `<dt>Market heat</dt><dd>{trace.heat}/5 as of {escape(trace.as_of)}</dd>`
end

local function spike(version: string?): string
	return if version then ` <span class="hint kill">spike after {escape(version)}</span>` else ""
end

-- Plays from each promo clip on each platform (top 5), or nothing before any clip brought one.
local function clipTable(clips: { Metrics.ClipPlays }): string
	if #clips == 0 then
		return ""
	end
	local rows = {}
	for i = 1, math.min(5, #clips) do
		local c = clips[i]
		table.insert(
			rows,
			`<tr><td>{escape(c.platform)}</td><td>{escape(c.clip)}</td><td class="n">{c.plays}</td></tr>`
		)
	end
	return `<table><tr><th>Platform</th><th>Clip</th><th>Plays</th></tr>{table.concat(rows)}</table>`
end

function Render.html(fixture: any, verdicts: any?, traces: { [string]: any }?): string
	local bySlug = {}
	for _, row in if verdicts then verdicts.games else {} do
		bySlug[row.slug] = row
	end
	local cards = {}
	for _, record in fixture.games do
		local s = Metrics.summarize(record)
		table.insert(
			cards,
			`<article><h2>{escape(s.name)}<span class="hint {s.hint}">{s.hint}</span></h2><dl>`
				.. `<dt>D1 retention</dt><dd>{percent(s.d1)}</dd><dt>D7 retention</dt><dd>{percent(
					s.d7
				)}</dd><dt>D30 retention</dt><dd>{percent(s.d30)}</dd>`
				.. `<dt>Avg session</dt><dd>{number(
					s.avgSessionSeconds and s.avgSessionSeconds / 60,
					"%.1f min"
				)}</dd>`
				.. `<dt>Robux per DAU</dt><dd>{number(s.robuxPerDau, "%.2f")}</dd>`
				.. `<dt>Errors per 1k DAU</dt><dd>{number(s.errorRate, "%.1f")}{spike(s.spikeAfter)}</dd>`
				.. `{nightly(bySlug[s.slug])}{market(traces and traces[s.slug])}</dl>{clipTable(
					s.clips
				)}</article>`
		)
	end
	return `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">`
		.. `<meta name="viewport" content="width=device-width, initial-scale=1">`
		.. `<title>slop-factory winners</title><style>{CSS}</style></head><body>`
		.. `<h1>Winners</h1><p class="meta">Recorded {escape(fixture.recordedAt or "?")}</p>`
		.. `<main>{table.concat(cards)}</main></body></html>\n`
end

return Render
