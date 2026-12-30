-- Kick/ban audit (#1756): the codebase has no admin commands and no ban path, so this
-- pins the invariant. A client can never kick or ban anyone: no Kick/Ban call may
-- appear in src/client, and every kick site anywhere is a server-side self-kick of the
-- joining player (save-load failure, session steal, full server) with a warn()/log()
-- audit line directly above it. A new call site, a targeted receiver or an unlogged
-- kick fails here — add to ALLOWED only by design, keeping the kick actor-only.
local fs = require("@lune/fs")

local ALLOWED = {
	["packages/framework/src/Saves.luau"] = true, -- load failure / session steal
	["templates/grow/src/server/init.server.luau"] = true, -- no free plot
	["templates/tycoon/src/server/init.server.luau"] = true, -- no free plot
}

local KICK = "(%S*)%s*[:%.]%s*[Kk]ick%w*%s*%("
local BAN = "[:%.]%s*[Bb]an%f[%A]%s*%(" -- :Ban( but not .banner( or .band(
local BAN_ASYNC = "[:%.]%s*Ban[A-Z]%w*%s*%(" -- :BanAsync( and friends
local REBIND = "local%s+player[%s,=]" -- a `local player` shadows the caller's handle

local function sources(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			sources(path, out)
		elseif string.find(name, "%.luau$") then
			table.insert(out, path)
		end
	end
	return out
end

-- Every kick/ban-looking call site in a file: { line, kind, receiver, above } where
-- `above` holds the few non-blank lines before it (the audit-log check reads them; the
-- window spans a wrapped `log(...)` call).
local function sites(path: string): { any }
	local found, recent, n = {}, {}, 0
	for line in string.gmatch(`{fs.readFile(path)}\n`, "(.-)\n") do
		n += 1
		local above = table.concat(recent, "\n")
		if line:find(BAN) or line:find(BAN_ASYNC) then
			table.insert(found, { line = n, kind = "ban", receiver = "", above = above })
		end
		for receiver in string.gmatch(line, KICK) do
			table.insert(found, { line = n, kind = "kick", receiver = receiver, above = above })
		end
		if line:find("%S") then
			table.insert(recent, line)
			if #recent > 4 then
				table.remove(recent, 1)
			end
		end
	end
	return found
end

local function allSites()
	local found = {}
	for _, template in fs.readDir("templates") do
		for _, area in { "client", "server", "shared" } do
			local dir = `templates/{template}/src/{area}`
			if fs.isDir(dir) then
				for _, path in sources(dir, {}) do
					for _, site in sites(path) do
						site.path = path
						table.insert(found, site)
					end
				end
			end
		end
	end
	for _, path in sources("packages/framework/src", {}) do
		for _, site in sites(path) do
			site.path = path
			table.insert(found, site)
		end
	end
	return found
end

local function logged(above: string): boolean
	return above:find("warn%s*%(") ~= nil or above:find("[%a_]*log%s*%(") ~= nil
end

return function(t)
	local found = allSites()

	t.test("client code never calls Kick or Ban", function()
		local bad = {}
		for _, site in found do
			if site.path:find("/src/client/", 1, true) then
				table.insert(bad, `{site.path}:{site.line}`)
			end
		end
		t.expect(#bad == 0, `kick/ban in client code: {table.concat(bad, ", ")}`)
	end)

	t.test("every kick site is allowlisted, actor-only and never a ban", function()
		local bad = {}
		for _, site in found do
			if site.kind ~= "kick" then
				table.insert(bad, `{site.path}:{site.line} is a ban call`)
			elseif not ALLOWED[site.path] then
				table.insert(bad, `{site.path}:{site.line} not in ALLOWED`)
			elseif site.receiver ~= "player" then
				table.insert(bad, `{site.path}:{site.line} kicks {site.receiver}, not the actor`)
			end
		end
		t.expect(#bad == 0, table.concat(bad, "; "))
		for path in ALLOWED do
			t.expect(fs.isFile(path), `{path} no longer exists: trim ALLOWED`)
			t.expect(#sites(path) > 0, `{path} has no kick left: trim ALLOWED`)
			t.expect(
				not fs.readFile(path):find(REBIND),
				`{path} binds a local player: the kicked handle must stay the caller's`
			)
		end
	end)

	t.test("every kick is announced on the audit log", function()
		local bad = {}
		for _, site in found do
			if site.kind == "kick" and not logged(site.above) then
				table.insert(bad, `{site.path}:{site.line}`)
			end
		end
		t.expect(#bad == 0, `kicks with no warn()/log() above: {table.concat(bad, ", ")}`)
	end)
end
