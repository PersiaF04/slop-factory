-- ServerFrame (#1756): the server-side twin of PerFrame — every per-frame hook under
-- templates/*/src/server and packages/framework/src, pinned with the owner that justifies
-- it. Heartbeat / Stepped / PreSimulation / PostSimulation run every frame on the server;
-- the RenderStepped family also appears in the shared framework tree (AvatarFx's charge-up
-- is client-run framework code, pinned at its connect). Each site is listed in SITES by
-- file — one "<trimmed line>\t<owner>" entry per connect, in source order. A NEW connection
-- without an owner entry fails here, and a removed one must drop its pin.
local fs = require("@lune/fs")

local SITES: { [string]: { string } } = {
	["packages/framework/src/AvatarFx.luau"] = {
		'connection = game:GetService("RunService").RenderStepped:Connect(function()\tthe transform charge-up\'s aura ramp and camera shake; client-run, self-disconnects when the charge lands',
	},
	["templates/defense/src/server/init.server.luau"] = {
		"RunService.Heartbeat:Connect(function(dt)\tthe match sim step — towers, waves and payouts; dead while no match runs, client sync already at 0.2 s",
	},
	["templates/obby/src/server/init.server.luau"] = {
		'game:GetService("RunService").Heartbeat:Connect(function(dt)\tthe spinner sweep — a kill bar\'s hit fidelity needs the full-rate turn, not teleports',
	},
	["templates/simulator/src/server/init.server.luau"] = {
		'game:GetService("RunService").Heartbeat:Connect(dive.step)\tthe dive sampler — gap-tolerant position samples each frame while a dive runs, an empty loop otherwise',
	},
}

-- The signals a scanned file can name, each matched as `.Name` (or `:BindToRenderStep`) so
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
		local server = `templates/{template}/src/server`
		if fs.isDir(server) then
			walk(server)
		end
	end
	walk("packages/framework/src")
	return found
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
end
