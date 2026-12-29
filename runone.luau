local process = require("@lune/process")
local name = process.args[1]
local spec = require("./tests/" .. name .. ".spec")
local passed, failed = 0, 0
spec({
	test = function(tname, fn)
		local ok, err = pcall(fn)
		if ok then passed += 1 else failed += 1; print(`FAIL {tname}\n  {err}`) end
	end,
	expect = function(c, m)
		if not c then error(m or "expectation failed", 2) end
	end,
})
print(`{name}: {passed} passed, {failed} failed`)
