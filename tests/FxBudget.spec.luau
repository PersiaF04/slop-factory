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

-- Server modules whose streams are another lane's to gate, with the reason.
local SERVER_KNOWN = {
	-- dune place (#1164, the dune lane's files): its SpiceDust thermals stream on Lite too
	["templates/simulator/src/server/DuneWorld.luau"] = true,
}

-- Why `source` gets around the budget, or nil. `tagged` also accepts a stream that carries
-- the WorldFx tag, which client/WorldFx gates (server modules, #1569).
local function bypass(source: string, tagged: boolean?): string?
	-- A streaming emitter (a Rate other than a literal 0) never passes fx.particles, so its
	-- Enabled must follow a gate somewhere in the file: Lite cuts particles (#1569).
	local lines = string.split(source, "\n")
	for n, line in lines do
		local lhs, rhs = string.match(line, "^%s*([%w_%.,%s]-)%s*=%s*(.*)$")
		if rhs == "" then
			rhs = lines[n + 1] -- stylua wraps a long multiple assignment after the =
		end
		local values = if rhs then string.split(rhs, ",") else {}
		for i, target in if lhs then string.split(lhs, ",") else {} do
			local var = string.match(target, "^%s*([%w_]+)%.Rate%s*$")
			local value = string.match(values[i] or "0", "^%s*(.-)%s*$")
			local gated = string.find(source, `{var}%.Enabled[%w_%.,%s]*=`)
				or tagged and string.find(source, `{var}:AddTag%("WorldFx"%)`)
			if var and value ~= "0" and not gated then
				return `streams particles from {var}.Rate with no gate on {var}.Enabled`
			end
		end
	end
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

	-- KiteWorld.juice() gates PlayerKites' flutter and rebirth sparkles; until a place's
	-- client hands it a Motion gate it reads only the OS setting, so Lite never reaches them.
	t.test("each place's client hands KiteWorld its Motion gate", function()
		for _, path in { `{CLIENT}/init.client.luau`, `{CLIENT}/AfkUi.luau` } do
			local source = fs.readFile(path)
			t.expect(string.find(source, "KiteWorld%)?%.use%(%s*[%w_%.]*motion") ~= nil, path)
		end
		-- The AFK and dune gates never sample the frame rate, so juice() adds KiteWorld's own
		-- low-end check (Device.read on its smoothed FPS) on top of whatever gate it holds.
		local world = fs.readFile(`{CLIENT}/KiteWorld.luau`)
		t.expect(string.find(world, "lowEnd = Device.read(fps).lowEnd", 1, true), "FPS sampled")
		t.expect(
			string.find(world, "return gate.enabled() and not lowEnd", 1, true),
			"juice() drops on a low frame rate in every place"
		)
	end)

	-- #1569: a server-built emitter that streams replicates to every client, where Lite never
	-- reached it. Its server gates Enabled itself, or tags it WorldFx for client/WorldFx.
	t.test("server-built streams follow Lite through WorldFx", function()
		local n = 0
		for _, dir in fs.readDir("templates") do
			local server = `templates/{dir}/src/server`
			for _, path in if fs.isDir(server) then files(server, {}) else {} do
				local why = string.match(bypass(fs.readFile(path), true) or "", "^streams.*")
				if SERVER_KNOWN[path] then
					t.expect(why ~= nil, `{path} is gated now: drop it from SERVER_KNOWN`)
				else
					t.expect(why == nil, `{path} {why}; tag it WorldFx`)
				end
				n += 1
			end
		end
		t.expect(n > 20, "the scan sees the servers")
		local client = fs.readFile(`{CLIENT}/init.client.luau`)
		t.expect(string.find(client, "require(script.WorldFx).mount(", 1, true), "WorldFx mounts")
		t.expect(bypass('s.Rate = 4\ns:AddTag("WorldFx")', true) == nil, "a tagged stream")
		t.expect(bypass('s.Rate = 4\ns:AddTag("WorldFx")') ~= nil, "clients can't tag around")
	end)

	t.test("the scan catches each way around the budget", function()
		t.expect(bypass("burst:Emit(40)") ~= nil and bypass('Instance.new("Highlight")') ~= nil)
		t.expect(bypass('make(\n\t"ViewportFrame",\n\t{}\n)') ~= nil, "a multi-line make")
		t.expect(bypass('if node:IsA("ViewportFrame") then') == nil, "a class check is fine")
		t.expect(bypass("fx.Rate, fx.LightEmission = 40, 1") ~= nil, "an ungated stream")
		t.expect(bypass("m.Rate = 0\nm.Rate, m.Enabled = r, on") == nil, "a gated stream")
		t.expect(bypass("m.Rate, m.Speed =\n\t\t4, 2") ~= nil, "a wrapped ungated stream")
	end)
end
