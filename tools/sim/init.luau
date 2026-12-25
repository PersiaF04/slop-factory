-- lune run tools/sim -- <spec.yaml> [--days N] (Lune needs the `--` before flags): simulates a game's economy (tools/sim/engine.luau)
-- against the curve rules in tools/sim/rules.json; exits 1 when the curve breaks.
local fs = require("@lune/fs")
local process = require("@lune/process")
local Sim = require("./sim")

local args = {}
for _, arg in process.args do
	if arg ~= "--" then
		table.insert(args, arg)
	end
end
local path, days = args[1], 7
if args[2] == "--days" then
	days = tonumber(args[3]) or 0
end
if not path or days <= 0 then
	print("usage: lune run tools/sim -- <spec.yaml> [--days N]")
	process.exit(2)
end
local report, breaks, pacing = Sim.spec(fs.readFile(path), days)
print(
	`{#report.unlocks} purchases in {days} days; first rebirth at {report.firstRebirth or "never"}`
)
for _, line in breaks do
	print(`FAIL {line}`)
end
-- Engagement pacing (hypothesis-tier rules): printed, gated per game by tests/Sim.spec.luau.
for _, line in pacing do
	print(`RULE {line}`)
end
process.exit(if #breaks == 0 then 0 else 1)
