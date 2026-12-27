-- The #1131 effects budget has one gate (#1146): no simulator client module, nor any framework
-- module it requires, bursts particles or makes a capped instance (Highlight, ViewportFrame,
-- CanvasGroup) except through client/ui/FxPool, which enforces FxPool.BUDGET. A framework
-- module that bursts must take a route the client hands FxPool to (ROUTED).
local fs = require("@lune/fs")

local CLIENT = "templates/simulator/src/client"
local POOL = `{CLIENT}/ui/FxPool.luau`
local CAPPED = { "Highlight", "ViewportFrame", "CanvasGroup" }
-- Framework module -> the client call that routes its bursts through FxPool.
local ROUTED = { Feedback = "Feedback.use({ particles = env.fx.particles" }

local function files(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			files(path, out)
		elseif string.match(name, "%.luau$") then
			table.insert(out, path)
		end
	end
	return out
end

-- Why `source` gets around the budget, or nil.
local function bypass(source: string): string?
	if string.find(source, ":Emit(", 1, true) then
		return "bursts particles with :Emit"
	end
	for _, class in CAPPED do
		for _, maker in { "Instance%.new", "make" } do
			if string.find(source, `{maker}%(%s*"{class}"`) then
				return `makes a {class}`
			end
		end
	end
	return nil
end

return function(t)
	t.test("client modules spend effects only through FxPool", function()
		local client, n = "", 0
		for _, path in files(CLIENT, {}) do
			if path ~= POOL then
				local source = fs.readFile(path)
				client ..= source
				n += 1
				local why = bypass(source)
				t.expect(why == nil, `{path} {why}; lease it from env.fx`)
			end
		end
		t.expect(n > 3 and bypass(fs.readFile(POOL)) ~= nil, "the scan sees the client and pool")

		-- #1569: a game's own client scripts get the same gate — Lite must reach every
		-- effect, so bursts and capped nodes go through the pool, never a bare Emit.
		for _, slug in fs.readDir("games") do
			local dir = `games/{slug}/client`
			if not fs.isDir(dir) then
				continue
			end
			for _, path in files(dir, {}) do
				local why = bypass(fs.readFile(path))
				t.expect(why == nil, `{path} {why}; effects route through the pool`)
			end
		end

		for name in string.gmatch(client, "require%(ReplicatedStorage%.Framework%.(%w+)%)") do
			local why = bypass(fs.readFile(`packages/framework/src/{name}.luau`))
			if why and ROUTED[name] then
				t.expect(string.find(client, ROUTED[name], 1, true), `{name} is not routed`)
			else
				t.expect(why == nil, `Framework {name} {why} outside FxPool`)
			end
		end
	end)

	t.test("the scan catches each way around the budget", function()
		t.expect(bypass("burst:Emit(40)") ~= nil and bypass('Instance.new("Highlight")') ~= nil)
		t.expect(bypass('make(\n\t"ViewportFrame",\n\t{}\n)') ~= nil, "a multi-line make")
		t.expect(bypass('if node:IsA("ViewportFrame") then') == nil, "a class check is fine")
	end)
end
