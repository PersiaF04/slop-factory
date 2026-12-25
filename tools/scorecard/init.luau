-- lune run tools/scorecard [out.md]: pass or fail per #295 bar item per template.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Score = require("./score")

local out = process.args[1] or "docs/scorecard.md"
local rows = Score.all("templates")
for _, row in rows do
	for _, item in Score.ITEMS do
		local r = row.results[item.key]
		print(`{row.name}\t{item.title}\t{if r.ok then "pass" else "FAIL"}\t{r.note}`)
	end
end
fs.writeFile(out, Score.markdown(rows))
print(`wrote {out}`)
