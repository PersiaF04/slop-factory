-- Temporary filtered runner (not committed).
local SPECS = {
	RaceView = require("./RaceView.spec"),
	RaceHud = require("./RaceHud.spec"),
	HudGate = require("./HudGate.spec"),
	DeviceCheck = require("./DeviceCheck.spec"),
	Placement = require("./Placement.spec"),
	Fit = require("./Fit.spec"),
}
local passed, failed = 0, 0
for suite, spec in SPECS do
	spec({
		test = function(name: string, fn: () -> ())
			local ok, err = pcall(fn)
			if ok then
				passed += 1
			else
				failed += 1
				print(`FAIL {suite}: {name}\n  {err}`)
			end
		end,
		expect = function(condition: any, message: string?)
			if not condition then
				error(message or "expectation failed", 2)
			end
		end,
	})
end
print(`{passed} passed, {failed} failed`)
