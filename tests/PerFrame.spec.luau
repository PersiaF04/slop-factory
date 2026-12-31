-- PerFrame (#1756): every per-frame client hook, pinned with the owner that justifies it.
-- RunService's RenderStepped / PreRender / PreAnimation / PreSimulation / PostSimulation /
-- Stepped / Heartbeat and BindToRenderStep all run every frame, so each site under
-- templates/*/src/client is listed in SITES by file — one "<trimmed line>\t<owner>" entry
-- per connect, in source order. A NEW connection without an owner entry fails here, and a
-- removed one must drop its pin. A signal handed to a module as a value (WorldFx's `step`,
-- an env `onStep`) is pinned at the hand-off line: the connect inside takes an injected
-- signal the scan can't see.
local fs = require("@lune/fs")

local SITES: { [string]: { string } } = {
	["templates/obby/src/client/init.client.luau"] = {
		"RunService.Heartbeat:Connect(function(dt)\tsprint stamina, the bar and WalkSpeed — a continuous mechanic",
	},
	["templates/simulator/src/client/AfkUi.luau"] = {
		"local c = RunService.PreRender:Connect(fn)\tthe env onStep handed to the AFK leg's motion modules",
	},
	["templates/simulator/src/client/CharacterPose.luau"] = {
		"RunService.Heartbeat:Connect(function(dt: number)\tthe critter pose scan, throttled by its PERIOD accumulator",
		"RunService.PreSimulation:Connect(function(dt: number)\tpose offsets layered after the Animator, before physics",
	},
	["templates/simulator/src/client/CritterNameplates.luau"] = {
		"bobbing = RunService.Heartbeat:Connect(function()\tnameplate hop/dip while critters are listed",
	},
	["templates/simulator/src/client/Cutscenes.luau"] = {
		"RunService:BindToRenderStep(Cutscenes.NAME, Enum.RenderPriority.Camera.Value, step)\tthe cutscene camera step, bound only while a beat plays",
	},
	["templates/simulator/src/client/DefencePlacement.luau"] = {
		'game:GetService("RunService").Heartbeat:Connect(function(dt: number)\tthe pad-proximity tray poll, throttled to STEP_EVERY',
	},
	["templates/simulator/src/client/DefenceView.luau"] = {
		'return game:GetService("RunService").RenderStepped:Connect(fn)\tthe env onFrame for the paper point\'s frame draw',
	},
	["templates/simulator/src/client/DuneClient.luau"] = {
		'local c = game:GetService("RunService").PreRender:Connect(fn)\tthe env onStep for the dune leg\'s motion modules',
		'game:GetService("RunService").PreRender,\tthe WorldFx hand-off: the SpiceDust emitters\' gate',
		"RunService:BindToRenderStep(\tWurmShake: a hit's short camera shake, bound only while motion is on",
		'game:GetService("RunService").RenderStepped:Connect(function()\tWurmView.step + the shop preview\'s turn; both early-out when idle',
	},
	["templates/simulator/src/client/GustView.luau"] = {
		'game:GetService("RunService").RenderStepped:Connect(function(dt)\tthe gust ribbon drawn locally each frame; gated by seed and low end',
	},
	["templates/simulator/src/client/init.client.luau"] = {
		"local c = game:GetService(\"RunService\").PreRender:Connect(fn)\tMotion's onStep (the #1132 UI contract's frame hook)",
		'game:GetService("RunService").Heartbeat:Connect(fn)\tSpaceSky\'s onStep: island sky and gravity reads',
		":BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, fn)\tenv.camera's bind: FOV punches and shakes at Camera+1",
		'game:GetService("RunService").PreRender:Connect(fn)\tKiteFade\'s onStep',
		'game:GetService("RunService").PreRender,\tthe WorldFx hand-off: the waterfall spray gate',
		'game:GetService("RunService").Heartbeat:Connect(require(script.ui.ZoneTransition).new({\tZoneTransition.step: sky band crossings',
		'game:GetService("RunService").Heartbeat:Connect(function(dt)\tthe shared windSways loop: card cords and critter breath',
		'local c = game:GetService("RunService").PreRender:Connect(fn)\tthe event kite locker\'s step',
		'local c = game:GetService("RunService").PreRender:Connect(fn)\tthe daily spin wheel\'s onStep',
		'local c = game:GetService("RunService").PreRender:Connect(fn)\tCritterDetail\'s turn step',
	},
	["templates/simulator/src/client/KiteWorld.luau"] = {
		"RunService.PreRender:Connect(function(dt: number)\tkite ribbon and tug, fps-smoothed and low-end gated",
	},
	["templates/simulator/src/client/MeadowSway.luau"] = {
		"RunService.Heartbeat:Connect(function(dt: number)\tthe grass and flower lean, on pick/step accumulators",
	},
	["templates/simulator/src/client/ObbyTutor.luau"] = {
		'return game:GetService("RunService").RenderStepped:Connect(fn)\tthe env onFrame for the climb\'s TutorOverlay',
	},
	["templates/simulator/src/client/RaceFly.luau"] = {
		"RunService.RenderStepped:Connect(function(dt)\tflight steering while armed; returns early between races",
	},
	["templates/simulator/src/client/RaceRigs.luau"] = {
		"RunService.RenderStepped:Connect(function(dt: number)\tbot glider easing, gated by the racing flag",
	},
	["templates/simulator/src/client/RaceTutor.luau"] = {
		"Run.RenderStepped:Connect(function(dt: number)\tthe first-run tutor's timeout, gated by eligible + racing",
	},
	["templates/simulator/src/client/RaceView.luau"] = {
		"RunService.RenderStepped:Connect(function()\tthe checkpoint pip pulse and boost meter placement, gated by racing",
	},
	["templates/simulator/src/client/RaidTutor.luau"] = {
		"return RunService.RenderStepped:Connect(fn)\tthe env onFrame for the raid's TutorOverlay",
	},
	["templates/simulator/src/client/RingsView.luau"] = {
		'game:GetService("RunService").RenderStepped:Connect(function()\tring trail placing and the fly-through PassRing check — gameplay hit detection',
	},
	["templates/simulator/src/client/StarfallMount.luau"] = {
		"RunService.PreSimulation:Connect(function()\tthe vent lift during catch rounds; the inRound check runs first",
	},
	["templates/simulator/src/client/StarfallTutor.luau"] = {
		"return RunService.RenderStepped:Connect(fn)\tthe env onFrame for the catch's TutorOverlay",
	},
	["templates/simulator/src/client/TangleTutor.luau"] = {
		'return game:GetService("RunService").RenderStepped:Connect(fn)\tthe env onFrame for the duel\'s TutorOverlay',
	},
	["templates/simulator/src/client/TangleView.luau"] = {
		'game:GetService("RunService").RenderStepped:Connect(function()\tthe duel tap window, dead while no duel is open',
	},
	["templates/simulator/src/client/WindMotes.luau"] = {
		"RunService.PreRender:Connect(function(dt: number)\tthe motes' emission rate, gated by motion and low end",
	},
	["templates/simulator/src/client/ui/CutscenePlayer.luau"] = {
		"RunService:BindToRenderStep(CutscenePlayer.STEP, Enum.RenderPriority.Camera.Value + 1, step)\tthe cutscene playback step, bound only while a card plays",
	},
	["templates/simulator/src/client/ui/DiveMount.luau"] = {
		"onStep = each(RunService.PreSimulation),\tDiveFlight's physics hook, returned as a disconnect",
		"onFrame = each(RunService.PreRender),\tDiveHud's frame hook, returned as a disconnect",
	},
	["templates/simulator/src/client/ui/HatchMount.luau"] = {
		"local c = run.PreRender:Connect(fn)\tthe hatch card's spin hook, released when the card closes",
	},
	["templates/simulator/src/client/ui/RaceLobbyCard.luau"] = {
		"RunService.RenderStepped:Connect(function(dt)\tthe lobby/count countdown repaint, throttled to PAINT_EVERY",
	},
	["templates/tame/src/client/init.client.luau"] = {
		"RunService.RenderStepped:Connect(function()\tthe taming meter fill and the followers' follow",
	},
	["templates/tycoon/src/client/init.client.luau"] = {
		"RunService.RenderStepped:Connect(function()\tthe cash roll, early-out once the shown value catches the target",
	},
}

-- The signals a client file can name, each matched as `.Name` (or `:BindToRenderStep`) so
-- `UnbindFromRenderStep` and type notes don't count; `%f[^%w_]` keeps `.PreRendered` out.
local SIGNALS = {
	{ "RenderStepped", "%.RenderStepped%f[^%w_]" },
	{ "PreRender", "%.PreRender%f[^%w_]" },
	{ "PreAnimation", "%.PreAnimation%f[^%w_]" },
	{ "PreSimulation", "%.PreSimulation%f[^%w_]" },
	{ "PostSimulation", "%.PostSimulation%f[^%w_]" },
	{ "Stepped", "%.Stepped%f[^%w_]" },
	{ "Heartbeat", "%.Heartbeat%f[^%w_]" },
	{ "BindToRenderStep", ":BindToRenderStep%f[^%w_]" },
}

-- file -> { { line, code, signal } }, only files with at least one per-frame site.
local function scan(): { [string]: { { any } } }
	local found = {}
	local function walk(dir: string)
		for _, file in fs.readDir(dir) do
			local path = `{dir}/{file}`
			if fs.isDir(path) then
				walk(path)
				continue
			end
			if not file:match("%.luau$") then
				continue
			end
			local sites, n = {}, 0
			for line in fs.readFile(path):gmatch("[^\n]+") do
				n += 1
				local comment = line:find("--", 1, true) or math.huge
				local at, signal = math.huge, nil
				for _, s in SIGNALS do
					local a = line:find(s[2])
					if a and a < comment and a < at then
						at, signal = a, s[1]
					end
				end
				if signal then
					table.insert(
						sites,
						{ line = n, code = line:match("^%s*(.-)%s*$"), signal = signal }
					)
				end
			end
			if sites[1] then
				found[path] = sites
			end
		end
	end
	for _, template in fs.readDir("templates") do
		local client = `templates/{template}/src/client`
		if fs.isDir(client) then
			walk(client)
		end
	end
	return found
end

-- #1569: a per-frame hook reuses what it draws (pools, a part built once at mount); it never
-- makes one. The body of each inline `function(` hook, up to its closing `end` at the
-- connect's indent, must hold no Instance.new, :Clone() or make(...) call.
local MAKERS = { "Instance%.new%(", ":Clone%(", "%f[%w_]make%(" }
local function makes(lines: { string }, at: number): number?
	local indent = #(lines[at]:match("^%s*") or "")
	for n = at + 1, #lines do
		local line = lines[n]
		if #(line:match("^%s*") or "") <= indent and line:match("^%s*end") then
			return nil
		end
		local code = line:gsub("%-%-.*$", "")
		for _, maker in MAKERS do
			if code:find(maker) then
				return n
			end
		end
	end
	return nil
end

-- SITES entries are "code\towner"; split once (tabs never appear mid-line in formatted Luau).
local function pinned(entries: { string }): { [string]: { n: number, owner: string } }
	local byCode = {}
	for _, entry in entries do
		local code, owner = entry:match("^(.-)\t(.*)$")
		local slot = byCode[code] or { n = 0, owner = owner }
		slot.n += 1
		byCode[code] = slot
	end
	return byCode
end

return function(t)
	local scanned = scan()

	t.test("every per-frame hook is pinned with an owner", function()
		local unpinned = {}
		for file, sites in scanned do
			local pins = pinned(SITES[file] or {})
			for _, site in sites do
				local slot = pins[site.code]
				if slot and slot.n > 0 then
					slot.n -= 1
				else
					table.insert(unpinned, `{file}:{site.line} ({site.signal}): {site.code}`)
				end
			end
		end
		t.expect(
			#unpinned == 0,
			`unpinned per-frame hooks — add a SITES entry with the owner that justifies each:\n  {table.concat(
				unpinned,
				"\n  "
			)}`
		)
	end)

	t.test("no pinned hook went away", function()
		local stale = {}
		for file, entries in SITES do
			local live = {} -- code -> scanned occurrences
			for _, site in scanned[file] or {} do
				live[site.code] = (live[site.code] or 0) + 1
			end
			for _, entry in entries do
				local code, owner = entry:match("^(.-)\t(.*)$")
				if (live[code] or 0) > 0 then
					live[code] -= 1
				else
					table.insert(stale, `{file}: {code} ({owner})`)
				end
			end
		end
		t.expect(
			#stale == 0,
			`stale pins — the hook moved or was removed; update or drop the SITES entry:\n  {table.concat(
				stale,
				"\n  "
			)}`
		)
	end)

	t.test("no per-frame hook makes an instance", function()
		local found, checked = {}, 0
		for file, sites in scanned do
			local lines, from = string.split(fs.readFile(file), "\n"), 1
			for _, site in sites do
				-- scan() numbers non-empty lines only, so find the site by its code
				local at = from
				while lines[at] and lines[at]:match("^%s*(.-)%s*$") ~= site.code do
					at += 1
				end
				from = at + 1
				local inline = lines[at] ~= nil and site.code:find("function%(") ~= nil
				checked += if inline then 1 else 0
				local n = if inline then makes(lines, at) else nil
				if n then
					table.insert(found, `{file}:{n}: {lines[n]:match("^%s*(.-)%s*$")}`)
				end
			end
		end
		t.expect(checked >= 15, `the scan reads the inline hooks' bodies ({checked})`)
		t.expect(#found == 0, `pool it or build it at mount:\n  {table.concat(found, "\n  ")}`)
		local hook =
			{ "x.Heartbeat:Connect(function()", '\tlocal p = Instance.new("Part")', "end)" }
		t.expect(makes(hook, 1) == 2, "the scan sees a make inside the hook")
		local after = { "x.Heartbeat:Connect(function()", "end)", 'Instance.new("Part")' }
		t.expect(makes(after, 1) == nil, "and stops at the hook's end")
		t.expect(makes({ "f(function()", "\tlocal c = m:Clone()" }, 1) == 2, "a Clone counts")
	end)
end
