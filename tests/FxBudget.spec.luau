-- The #1131 effects budget has one gate (#1146): no simulator client module, nor any framework
-- module it requires, bursts particles or makes a capped instance (Highlight, ViewportFrame,
-- CanvasGroup) except through client/ui/FxPool, which enforces FxPool.BUDGET. A framework
-- module that bursts must take a route the client hands FxPool to (ROUTED).
-- #1569 adds the streaming classes: a Trail, Beam, Fire, Smoke, Sparkles or Explosion drawn
-- every frame once parented must see a Lite gate (an .Enabled write, or the WorldFx tag on
-- the server) — or sit in the allowlist below, each entry with its reason. The same gate
-- covers the classes Lite can still drop: post-effects, lights and the Terrain's Clouds.
-- Sky and Atmosphere carry no Enabled — they are the place's look, never audited here.
-- #2152 closes the write that merely exists: an .Enabled/.Rate write or an :Emit used to
-- pass wherever it lived, so DefenceFx's volley Beams — Enabled flipped per hit event —
-- read exactly like a Lite-gated one. Now every write that can switch an audited effect
-- on must sit where a gate's name reaches it (the outermost enclosing function's span);
-- writes of false/nil/0 only ever park the effect, and the WorldFx tag gates wholesale.
local fs = require("@lune/fs")

local CLIENT = "templates/simulator/src/client"
local POOL = `{CLIENT}/ui/FxPool.luau`
local CAPPED = { "Highlight", "ViewportFrame", "CanvasGroup" }
local STREAMING = { "Trail", "Beam", "Fire", "Smoke", "Sparkles", "Explosion" }
local LITEFX = {
	"ColorCorrectionEffect",
	"BloomEffect",
	"SunRaysEffect",
	"DepthOfFieldEffect",
	"BlurEffect",
	"PointLight",
	"SpotLight",
	"SurfaceLight",
	"Clouds",
}
-- Framework module -> the client call that routes its bursts through FxPool.
local ROUTED = { Feedback = "Feedback.use({ particles = env.fx.particles" }

-- A Lite gate's names in code (#1569): Effects.lite / fx.lite, motion.enabled / motion.lite,
-- world.juice, Device.read(fps).lowEnd. The audit is a text scan — a name standing in the
-- write's scope is the gate it can see, not a proof the write is control-dependent on it.
local GATES = { "lite", "juice", "motion", "lowEnd" }

-- Ungated streaming sites that are the thing itself — a craft's rigging, a worn cosmetic, a
-- cheap telegraph — not juice. Keyed `path:line` of the flagged line — the `local v =
-- ...new("Class")` or the ungated write; an entry the scan no longer flags (the site moved
-- or grew a real gate) is stale and fails.
local ALLOWLIST = {
	["templates/simulator/src/client/KiteWorld.luau:81"] = "the kite string Beam is the craft's rigging and always draws; the streamer and the gust swell are its juice",
	["templates/simulator/src/client/RaceFly.luau:213"] = "the wing bridle Beams are the glider's structure, drawn like the rig itself",
	["templates/simulator/src/server/DuneWorld.luau:287"] = "one cheap Beam ribbon stays so the invisible thermal column still reads once Lite mutes its SpiceDust",
	["templates/simulator/src/server/World.luau:641"] = "the pet leash's line is the tether itself, drawn in place of a visible RopeConstraint",
	["templates/obby/src/server/init.server.luau:90"] = "the equipped trail is the checkpoint reward itself, worn like the avatar's outfit",
	["templates/simulator/src/client/StarfallDrops.luau:70"] = "a drop's glow is built only under `if not lite`; Lite never parents one",
	["templates/simulator/src/server/DuneWorld.luau:396"] = "the plume is the Wurm's breach telegraph — Dune's rumble poll flips burrow.plume.Enabled; it stays under Lite so the surfacing still warns, like the thermal ribbon above",
	["templates/rng/src/server/World.luau:48"] = "the roll orb's glow is the shrine's look; rng's client mounts no WorldFx to gate it",
	["templates/rng/src/server/init.server.luau:178"] = "the wisp's glow is the equipped cosmetic's look; rng's client mounts no WorldFx",
	-- One cloud layer is the place's sky build; these templates' clients mount no WorldFx
	-- to drop it under Lite (simulator's does, and its clouds carry the tag).
	["templates/collector/src/server/World.luau:121"] = "one cloud layer is the place's sky build; collector's client mounts no WorldFx",
	["templates/defense/src/server/World.luau:97"] = "one cloud layer is the place's sky build; defense's client mounts no WorldFx",
	["templates/fighter/src/server/World.luau:180"] = "one cloud layer is the place's sky build; fighter's client mounts no WorldFx",
	["templates/grow/src/server/World.luau:116"] = "one cloud layer is the place's sky build; grow's client mounts no WorldFx",
	["templates/obby/src/server/World.luau:96"] = "one cloud layer is the place's sky build; obby's client mounts no WorldFx",
	["templates/raise/src/server/World.luau:175"] = "one cloud layer is the place's sky build; raise's client mounts no WorldFx",
	["templates/rng/src/server/World.luau:123"] = "one cloud layer is the place's sky build; rng's client mounts no WorldFx",
	["templates/rpg/src/server/World.luau:214"] = "one cloud layer is the place's sky build; rpg's client mounts no WorldFx",
	["templates/tame/src/server/World.luau:165"] = "one cloud layer is the place's sky build; tame's client mounts no WorldFx",
	["templates/tycoon/src/server/World.luau:128"] = "one cloud layer is the place's sky build; tycoon's client mounts no WorldFx",
}
-- `path:line` entries the scan consumed, so stale ones fail.
local usedAllow: { [string]: boolean } = {}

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

-- The 1-based line a byte position in `source` starts on.
local function lineOf(source: string, pos: number): number
	local _, nl = string.gsub(string.sub(source, 1, pos - 1), "\n", "")
	return nl + 1
end

-- The first line of the outermost function enclosing line `n` — indent is the brace here:
-- a `function` opener shallower than the last one seen encloses everything deeper. Module
-- level answers 1, so a top-level write sees the whole chunk above it. `code` is the
-- source's lines with `--` comments dropped: a gate's name in prose is not a check.
local function scopeStart(code: { string }, n: number): number
	local start, min = 1, #(string.match(code[n], "^%s*") or "")
	for i = n - 1, 1, -1 do
		local indent = #(string.match(code[i], "^%s*") or "")
		if indent < min and string.find(code[i], "%f[%w_]function%f[^%w_]") then
			start, min = i, indent
			if indent == 0 then
				break
			end
		end
	end
	return start
end

-- Does a Lite gate's name appear anywhere from the write's outermost scope to its line?
-- The write line itself counts — `tr.Enabled = juice` is the gate applied.
local function gatedAt(code: { string }, n: number): boolean
	local chunk = table.concat(code, "\n", scopeStart(code, n), n)
	for _, gate in GATES do
		if string.find(chunk, `%f[%w_]{gate}%f[^%w_]`) then
			return true
		end
	end
	return false
end

-- Why `source` gets around the budget, or nil, and the line it happens on. `tagged` also
-- accepts a stream that carries the WorldFx tag, which client/WorldFx gates (server
-- modules, #1569). A `path:line` in ALLOWLIST passes and records itself in `seen`.
local function bypass(
	source: string,
	tagged: boolean?,
	path: string?,
	seen: { [string]: boolean }?
): (string?, number?)
	local function allowed(n: number): boolean
		local key = path and `{path}:{n}`
		if key and ALLOWLIST[key] then
			if seen then
				seen[key] = true
			end
			return true
		end
		return false
	end
	-- A streaming emitter (a Rate other than a literal 0) never passes fx.particles, so its
	-- Enabled must follow a gate somewhere in the file: Lite cuts particles (#1569).
	local lines = string.split(source, "\n")
	local code = {}
	for i, line in lines do
		code[i] = (string.gsub(line, "%-%-.*$", ""))
	end
	-- `vars` is every audited var (an Instance.new/make local of a streaming or
	-- Lite-droppable class, or a var whose .Rate ever goes nonzero); `writes` is every
	-- `v.Enabled` / `v.Rate` / `v:Emit` site, checked against the gate below the loop.
	local vars: { [string]: string } = {}
	local writes: { { var: string, prop: string, line: number, value: string } } = {}
	for n, line in lines do
		for var in string.gmatch(line, "([%w_]+):Emit%(") do
			table.insert(writes, { var = var, prop = "Emit", line = n, value = "" })
		end
		local lhs, rhs = string.match(line, "^%s*([%w_%.,%s]-)%s*=%s*(.*)$")
		if rhs == "" then
			rhs = lines[n + 1] -- stylua wraps a long multiple assignment after the =
		end
		local values = if rhs then string.split(rhs, ",") else {}
		for i, target in if lhs then string.split(lhs, ",") else {} do
			local value = string.match(values[i] or "0", "^%s*(.-)%s*$")
			local wvar, wprop = string.match(target, "([%w_]+)%.([%a]+)%s*$")
			if wprop == "Enabled" or wprop == "Rate" then
				table.insert(writes, { var = wvar, prop = wprop, line = n, value = value })
			end
			local var = string.match(target, "^%s*([%w_]+)%.Rate%s*$")
			if var and value ~= "0" then
				vars[var] = "rate"
			end
			local gated = string.find(source, `{var}%.Enabled[%w_%.,%s]*=`)
				or tagged and string.find(source, `{var}:AddTag%("WorldFx"%)`)
			if var and value ~= "0" and not gated and not allowed(n) then
				return `streams particles from {var}.Rate with no gate on {var}.Enabled`, n
			end
		end
		-- A `local a, b = ...` constructing a streaming or Lite-droppable class: that var
		-- needs the same gate.
		if lhs and string.match(lhs, "^%s*local%s") then
			for i, raw in values do
				local class = string.match(raw, '[%w_%.]*Instance%.new%(%s*"(%a+)')
					or string.match(raw, '[%w_%.]*make%(%s*"(%a+)')
				local streaming = class ~= nil and table.find(STREAMING, class) ~= nil
				if class and (streaming or table.find(LITEFX, class)) then
					local var = string.match(string.split(lhs, ",")[i] or "", "([%w_]+)%s*$")
					if var then
						vars[var] = class
					end
					local gated = var ~= nil
						and (
							string.find(source, `{var}%.Enabled[%w_%.,%s]*=`) ~= nil
							or (tagged and string.find(source, `{var}:AddTag%("WorldFx"%)`) ~= nil)
						)
					if not gated and not allowed(n) then
						local verb = if streaming then "streams" else "runs"
						return `{verb} a {class} from {var} with no gate on {var}.Enabled`, n
					end
				end
			end
		end
	end
	for _, w in writes do
		local class = vars[w.var]
		local lit = string.match(w.value, "^%S+") -- leading token: "false -- a note" is false
		local off = w.prop == "Enabled" and (lit == "false" or lit == "nil")
			or w.prop == "Rate" and lit == "0"
		local taggedVar = tagged and string.find(source, `{w.var}:AddTag%("WorldFx"%)`) ~= nil
		if
			class
			and not off
			and not taggedVar
			and not gatedAt(code, w.line)
			and not allowed(w.line)
		then
			local verb = if class == "rate" or table.find(STREAMING, class)
				then "streams"
				else "runs"
			return `{verb} {w.var}.{w.prop} outside a Lite gate`, w.line
		end
	end
	local emit = string.find(source, ":Emit(", 1, true)
	if emit and not allowed(lineOf(source, emit)) then
		return "bursts particles with :Emit", lineOf(source, emit)
	end
	for _, class in CAPPED do
		for _, maker in { "Instance%.new", "make" } do
			local at = string.find(source, `{maker}%(%s*"{class}"`)
			if at and not allowed(lineOf(source, at)) then
				return `makes a {class}`, lineOf(source, at)
			end
		end
	end
	return nil
end

return function(t)
	t.test("client modules spend effects only through FxPool", function()
		local client, n = "", 0
		for _, dir in fs.readDir("templates") do
			local dirClient = `templates/{dir}/src/client`
			for _, path in if fs.isDir(dirClient) then files(dirClient, {}) else {} do
				if path ~= POOL then
					local source = fs.readFile(path)
					if dir == "simulator" then
						client ..= source
					end
					n += 1
					local why, at = bypass(source, nil, path, usedAllow)
					t.expect(why == nil, `{path}:{at} {why}; lease it from env.fx`)
				end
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
				local why, at = bypass(fs.readFile(path), nil, path, usedAllow)
				t.expect(why == nil, `{path}:{at} {why}; effects route through the pool`)
			end
		end

		for name in string.gmatch(client, "require%(ReplicatedStorage%.Framework%.(%w+)%)") do
			local path = `packages/framework/src/{name}.luau`
			local why = bypass(fs.readFile(path), nil, path, usedAllow)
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
		for _, path in
			{ `{CLIENT}/init.client.luau`, `{CLIENT}/AfkUi.luau`, `{CLIENT}/DuneClient.luau` }
		do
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

	-- #1569: a server-built emitter or Lite-droppable node replicates to every client, where
	-- Lite never reached it. Its server gates Enabled itself, or tags it WorldFx for
	-- client/WorldFx, which now switches tagged lights, post-effects and cloud layers too.
	t.test("server-built streams follow Lite through WorldFx", function()
		local n = 0
		for _, dir in fs.readDir("templates") do
			local server = `templates/{dir}/src/server`
			for _, path in if fs.isDir(server) then files(server, {}) else {} do
				local why, at = bypass(fs.readFile(path), true, path, usedAllow)
				local lite = if why
					then string.match(why, "^streams") or string.match(why, "^runs")
					else nil
				t.expect(lite == nil, `{path}:{at} {why}; tag it WorldFx`)
				n += 1
			end
		end
		t.expect(n > 20, "the scan sees the servers")
		local client = fs.readFile(`{CLIENT}/init.client.luau`)
		t.expect(string.find(client, "require(script.WorldFx).mount(", 1, true), "WorldFx mounts")
		-- The dune place early-returns before that mount, so its client gates its own (#1569).
		local dune = fs.readFile(`{CLIENT}/DuneClient.luau`)
		t.expect(
			string.find(dune, "WorldFx).mount(", 1, true) ~= nil,
			"the dune client mounts WorldFx"
		)
		t.expect(bypass('s.Rate = 4\ns:AddTag("WorldFx")', true) == nil, "a tagged stream")
		t.expect(bypass('s.Rate = 4\ns:AddTag("WorldFx")') ~= nil, "clients can't tag around")
	end)

	t.test("the scan catches each way around the budget", function()
		t.expect(bypass("burst:Emit(40)") ~= nil and bypass('Instance.new("Highlight")') ~= nil)
		t.expect(bypass('make(\n\t"ViewportFrame",\n\t{}\n)') ~= nil, "a multi-line make")
		t.expect(bypass('if node:IsA("ViewportFrame") then') == nil, "a class check is fine")
		t.expect(bypass("fx.Rate, fx.LightEmission = 40, 1") ~= nil, "an ungated stream")
		t.expect(bypass("m.Rate = 0\nm.Rate, m.Enabled = r, lite()") == nil, "a gated stream")
		t.expect(
			bypass("m.Rate = 0\nm.Rate, m.Enabled = r, on") ~= nil,
			"an Enabled write alone is no gate"
		)
		t.expect(bypass("m.Rate, m.Speed =\n\t\t4, 2") ~= nil, "a wrapped ungated stream")
		-- Streaming classes (#1569): an .Enabled write or the WorldFx tag is the gate.
		t.expect(bypass('local tr = Instance.new("Trail")') ~= nil, "an ungated Trail")
		t.expect(
			bypass('local tr = Instance.new("Trail")\ntr.Enabled = false') == nil,
			"a gated Trail"
		)
		t.expect(
			bypass('local t, a =\n\tInstance.new("Trail"), Instance.new("Attachment")') ~= nil,
			"a wrapped Trail"
		)
		t.expect(bypass('local b = make("Beam")') ~= nil, "a made Beam")
		t.expect(bypass('rbx.Instance.new("Sparkles")') == nil, "a field's class isn't a local")
		-- Lite-droppable classes (#1569): post-effects, lights, Clouds — the same gate.
		t.expect(bypass('local l = Instance.new("PointLight")') ~= nil, "an ungated light")
		t.expect(
			bypass('local l = Instance.new("PointLight")\nl.Enabled = lite()') == nil,
			"a gated light"
		)
		t.expect(
			bypass('local g = Instance.new("ColorCorrectionEffect")', true) ~= nil,
			"an ungated grade"
		)
		t.expect(
			bypass('local g = Instance.new("ColorCorrectionEffect")\ng:AddTag("WorldFx")', true)
				== nil,
			"a tagged grade passes the server gate"
		)
		-- Sky and Atmosphere have no Enabled: the place's look, never a violation.
		t.expect(bypass('local s = Instance.new("Sky")') == nil, "Sky is never flagged")
		t.expect(bypass('local a = Instance.new("Atmosphere")') == nil, "nor is Atmosphere")
		-- #2152: a write that merely exists used to pass — an Enabled flipped per hit event
		-- read exactly like a gated one. Every write that can switch the effect on must
		-- sit inside a scope naming lite/juice/motion/lowEnd; writes of false/nil/0 park.
		t.expect(
			bypass(
				'local b = Instance.new("Beam")\nhit:Connect(function()\n\tb.Enabled = true\nend)'
			) ~= nil,
			"an Enabled flipped per event is no Lite gate"
		)
		t.expect(
			bypass(
				'local b = Instance.new("Beam")\nhit:Connect(function()\n\tif lite() then return end\n\tb.Enabled = true\nend)'
			) == nil,
			"a Lite check ahead of the write counts"
		)
		t.expect(
			bypass('local b = Instance.new("Beam")\nb.Enabled = juice()') == nil,
			"the write's own gate counts"
		)
		t.expect(
			bypass(
				'local b = Instance.new("Beam")\nlocal function park()\n\tb.Enabled = false\nend'
			) == nil,
			"a write of false only parks the effect"
		)
		t.expect(
			bypass(
				"local function f()\n\tif not lite then return end\n\tm.Rate = 4\nend\nlocal function g()\n\tm.Enabled = on\nend"
			) ~= nil,
			"an ungated enable on a streaming emitter"
		)
		t.expect(
			bypass(
				"local m\nlocal function f()\n\tif juice() then\n\t\tm.Rate, m.Enabled = 4, true\n\tend\nend"
			) == nil,
			"a gated stream"
		)
		-- An allowlisted `path:line` passes and records itself; elsewhere the same site fails.
		local seen = {}
		local key = "templates/simulator/src/client/KiteWorld.luau:81"
		local padded = string.rep("\n", 80) .. 'local beam = Instance.new("Beam")'
		t.expect(
			bypass(padded, nil, "templates/simulator/src/client/KiteWorld.luau", seen) == nil,
			"an allowlisted site passes"
		)
		t.expect(seen[key] == true, "the entry is consumed")
		t.expect(bypass(padded, nil, "other/path.luau") ~= nil, "the same site elsewhere fails")
	end)

	-- An allowlist entry is a living exception: once the site is gated or moves, the stale
	-- entry fails here instead of quietly widening the loophole (LocalizationCoverage's idiom).
	t.test("every allowlist entry names a live ungated site", function()
		for key in ALLOWLIST do
			t.expect(usedAllow[key] == true, `stale allowlist entry: {key}`)
		end
	end)
end
