-- Streamed waits (#1569): with StreamingEnabled a client only holds the world near it, so
-- a WaitForChild on workspace content yields forever unless that content always streams.
-- #1604 + #1630: the simulator client waited on Race/RacePad before `layers.mount`, the
-- course never streamed in whole, and a place built from main opened with no HUD. Every
-- client WaitForChild chain rooted at `workspace` must pass through a Model the server
-- marks Persistent, or consist only of Folders (non-spatial, replicated at join).
-- Servers hold the whole DataModel, so their waits are not streaming-bound.
local fs = require("@lune/fs")

local function files(dir: string, out: { string }): { string }
	if fs.isDir(dir) then
		for _, name in fs.readDir(dir) do
			local path = `{dir}/{name}`
			if fs.isDir(path) then
				files(path, out)
			elseif string.match(name, "%.luau$") then
				table.insert(out, path)
			end
		end
	end
	return out
end

-- The names a server source builds as Persistent models and as Folders.
local function built(
	source: string,
	into: { persistent: { [string]: true }, folders: { [string]: true } }
)
	local lines = string.split(source, "\n")
	local names = {} -- var -> literal Name, as the source sets it
	local folders = {} -- vars made with Instance.new("Folder")
	for _, line in lines do
		local mk, made = string.match(line, 'local%s+([%w_]+)%s*=%s*[%w_%.]*%(%s*"([^"]+)"')
		if mk and string.find(line, "Instance%.new") then
			folders[mk] = if made == "Folder" then true else nil
		elseif mk then
			names[mk] = made -- a helper such as model("Plaza", root)
		end
		-- `a.Name, b.X = "N", y` or `a.Name = "N"`: pair each target with its value.
		local lhs, rhs = string.match(line, "^%s*([%w_%.,%s]-)%s*=%s*(.+)$")
		if lhs and string.find(lhs, "%.") and not string.find(lhs, "^local") then
			local targets, values = string.split(lhs, ","), string.split(rhs, ",")
			for i, target in targets do
				local v, field = string.match(target, "^%s*([%w_]+)%.([%w_]+)%s*$")
				local value = values[i] and string.match(values[i], "^%s*(.-)%s*$") or ""
				if field == "Name" then
					names[v :: string] = string.match(value, '^"([^"]+)"$')
				elseif field == "ModelStreamingMode" and string.find(value, "Persistent$") then
					if names[v :: string] then
						into.persistent[names[v :: string]] = true
					end
				end
			end
		end
	end
	for v in folders do
		if names[v] then
			into.folders[names[v]] = true
		end
	end
end

-- Every chain of WaitForChild names a client source walks from `workspace`.
local function chains(source: string): { { string } }
	local out, vars = {}, {} -- var -> the chain it holds
	for _, line in string.split(source, "\n") do
		local from = 1
		while true do
			local s, e, recv = string.find(line, "([%w_]+):WaitForChild%(", from)
			if not s then
				break
			end
			local base = if recv == "workspace" then {} else vars[recv :: string]
			local chain, rest = nil, string.sub(line, (s :: number) + #recv)
			if base then
				chain = table.clone(base)
				for name in
					string.gmatch(
						string.match(rest, '^[:%w_%(%)"%s,]*') or "",
						':WaitForChild%(%s*"([^"]+)"'
					)
				do
					table.insert(chain, name)
				end
				if string.match(rest, '^:WaitForChild%(%s*[^"%s]') then
					table.insert(chain, "?") -- a computed name the scan cannot verify
				end
				table.insert(out, chain)
				local var = string.match(string.sub(line, 1, s - 1), "local%s+([%w_]+)%s*=%s*$")
				if var then
					vars[var] = chain
				end
			end
			from = (e :: number) + 1
		end
	end
	return out
end

-- Why `chain` can hang under streaming, or nil.
local function hangs(chain: { string }, known: any): string?
	local folders = true
	for _, name in chain do
		if known.persistent[name] then
			return nil
		end
		folders = folders and known.folders[name] == true
	end
	return if folders then nil else "waits on streamed content"
end

return function(t)
	-- Each client is checked against what its own template's server builds.
	local clients, known = {}, {}
	for _, template in fs.readDir("templates") do
		known[template] = { persistent = {}, folders = {} }
		for _, path in files(`templates/{template}/src/server`, {}) do
			built(fs.readFile(path), known[template])
		end
		for _, path in files(`templates/{template}/src/client`, {}) do
			table.insert(clients, { path = path, template = template })
		end
	end
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		local template = fs.isFile(spec)
			and string.match(fs.readFile(spec), "\ntemplate:%s*([%w_-]+)")
		for _, path in if template then files(`games/{slug}/client`, {}) else {} do
			table.insert(clients, { path = path, template = template })
		end
	end

	t.test("no client waits forever on streamed world content", function()
		local seen = 0
		for _, client in clients do
			local path = client.path
			for _, chain in chains(fs.readFile(path)) do
				seen += 1
				local why = hangs(chain, known[client.template])
				t.expect(why == nil, `{path} {why}: workspace.{table.concat(chain, ".")}`)
			end
		end
		t.expect(seen >= 2, "the scan sees the simulator race and tame waits")
	end)

	t.test("the simulator HUD mounts after the race course it waits on", function()
		local source = fs.readFile("templates/simulator/src/client/init.client.luau")
		local mount = string.find(source, "\nlayers.mount(", 1, true)
		t.expect(mount ~= nil, "the client mounts its layers at top level")
		local before = chains(string.sub(source, 1, mount :: number))
		t.expect(#before >= 1, "the race wait sits before layers.mount")
		local sim = known.simulator
		t.expect(sim.persistent.Race and sim.persistent.Plaza, "Race and Plaza stream Persistent")
	end)

	t.test("the Starfall mount waits for its Persistent bowl without a startup timeout", function()
		local source = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(
			string.find(source, 'workspace:WaitForChild("StarfallBowl")', 1, true) ~= nil,
			"the mount survives a slow build or join replication"
		)
		t.expect(
			string.find(source, 'workspace:WaitForChild("StarfallBowl", 60)', 1, true) == nil,
			"no 60 s race"
		)
	end)

	t.test("the scan catches the #1630 regression and reads both build styles", function()
		local k = { persistent = {}, folders = {} }
		built('local root = Instance.new("Model")\nroot.Name, root.Parent = "Race", parent\n', k)
		built('local f = Instance.new("Folder")\nf.Name, f.Parent = "Wild", workspace\n', k)
		built(
			'local p = model("Plaza", root)\np.ModelStreamingMode = Enum.ModelStreamingMode.Persistent\n',
			k
		)
		built('m.Name, m.ModelStreamingMode = "Keep", Enum.ModelStreamingMode.Persistent\n', k)
		t.expect(
			not k.persistent.Race and k.folders.Wild and k.persistent.Plaza and k.persistent.Keep
		)
		local c = chains(
			'local c = workspace:WaitForChild("World"):WaitForChild("Race")\nc:WaitForChild("Pad")\n'
		)
		t.expect(#c == 2 and table.concat(c[2], ".") == "World.Race.Pad", "follows a local")
		t.expect(hangs(c[2], k) ~= nil, "a non-Persistent course hangs the HUD")
		t.expect(hangs({ "Wild" }, k) == nil and hangs({ "World", "Plaza", "Sign" }, k) == nil)
		t.expect(hangs(chains("workspace:WaitForChild(name)")[1], k) ~= nil, "computed names fail")
	end)
end
