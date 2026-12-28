local process = require("@lune/process")
local name = assert(process.args[1], "usage: lune run tests/_one <Spec>")
local spec = require(`./{name}.spec`)
local passed, failed = 0, 0
spec({
	test = function(n: string, fn: () -> ())
		local ok, err = pcall(fn)
		if ok then
			passed += 1
		else
			failed += 1
			print(`FAIL {n}\n  {err}`)
		end
	end,
	expect = function(c: any, m: string?)
		if not c then
			error(m or "expectation failed", 2)
		end
	end,
})
print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 and passed > 0 then 0 else 1)
