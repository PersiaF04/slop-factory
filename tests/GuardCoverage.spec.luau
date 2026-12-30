-- GuardCoverage (#1756): every client->server remote input path is schema-guarded, with a
-- zero allowlist. The pinned contract:
--   * every `OnServerEvent` in the scanned sources is an `OnServerEvent:Connect(Remote.guard(`
--     and every Remote.guard options table assigns a non-nil `checks` (the schema; {} for
--     a no-arg intent still rejects stray args) and a `handler`;
--   * no remote is declared with its handler in the checks slot (`call("Name", function(`);
--   * RemoteFunctions can't ride Remote.guard — it drops the handler's return and a
--     RemoteFunction must reply — so each `OnServerInvoke` is an inline handler that
--     rate-limits (`:allow(`) and `type(`-checks its arguments past `player`.
-- Outbound-only RemoteEvents (FighterSync, Cutscene, ...) never connect OnServerEvent —
-- the server trusts its own payloads, so they legitimately carry no schema.
local fs = require("@lune/fs")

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

-- Is `pos` inside a line comment? Doc comments quote `Remote.guard({ ... })` as prose.
local function inComment(text: string, pos: number): boolean
	local line = string.match(string.sub(text, 1, pos - 1), "[^\n]*$") or ""
	return string.find(line, "%-%-") ~= nil
end

-- Is `key` assigned a real value in a call's options table (anything but nil)?
local function assigns(block: string, key: string): boolean
	local value = string.match(block, key .. "%s*=%s*(%S+)")
	return value ~= nil and not string.find(value, "^nil%f[%A]")
end

return function(t)
	-- `servers` is only the server trees (the declaration scan must not flag client UI's
	-- `("event", function(` binds); `files` adds the framework, which guards remotes of
	-- its own (Accessibility, Leaderboards, LiveOps).
	local servers = {}
	for _, template in fs.readDir("templates") do
		local server = `templates/{template}/src/server`
		if fs.isDir(server) then
			sources(server, servers)
		end
	end
	local files = table.clone(servers)
	sources("packages/framework/src", files)

	t.test("every OnServerEvent is a Remote.guard connect", function()
		local seen = 0
		for _, path in files do
			local text = fs.readFile(path)
			for pos in string.gmatch(text, "()OnServerEvent") do
				if not inComment(text, pos) then
					seen += 1
					local ok = string.find(
						string.sub(text, pos),
						"^OnServerEvent%s*:%s*Connect%(%s*Remote%.guard%("
					)
					t.expect(ok ~= nil, `{path}: OnServerEvent connected without Remote.guard`)
				end
			end
		end
		t.expect(seen > 15, `found {seen} OnServerEvent sites`)
	end)

	t.test("every Remote.guard options table assigns checks and handler", function()
		local seen = 0
		for _, path in files do
			local text = fs.readFile(path)
			for pos, opts in string.gmatch(text, "()Remote%.guard%(%s*(%b{})") do
				if not inComment(text, pos) then
					seen += 1
					t.expect(assigns(opts, "checks"), `{path}: Remote.guard without checks`)
					t.expect(assigns(opts, "handler"), `{path}: Remote.guard without handler`)
				end
			end
		end
		t.expect(seen > 15, `found {seen} Remote.guard calls`)
	end)

	t.test("no remote is declared with its handler in the checks slot", function()
		for _, path in servers do
			local text = fs.readFile(path)
			for pos, call, name in string.gmatch(text, '()([%w_]+)%(%s*"(%w+)"%s*,%s*function') do
				if not inComment(text, pos) then
					t.expect(false, `{path}: {call}("{name}", function(... has no checks`)
				end
			end
		end
	end)

	t.test("every OnServerInvoke rate-limits and type-checks its arguments", function()
		local seen = 0
		for _, path in files do
			local text = fs.readFile(path)
			for indent, pos in string.gmatch(text, "\n([ \t]*)[^\n]-()OnServerInvoke") do
				if not inComment(text, pos) then
					seen += 1
					local params = string.match(
						string.sub(text, pos),
						"^OnServerInvoke%s*=%s*function%(([^)]*)%)"
					)
					t.expect(params, `{path}: OnServerInvoke must be an inline handler`)
					local close = string.find(text, `\n{indent}end%f[%A]`, pos)
					local body = string.sub(text, pos, close or pos + 2000)
					t.expect(
						string.find(body, "[%w_]+:allow%("),
						`{path}: OnServerInvoke handler never rate-limits`
					)
					-- A parameter after `player` is client input: it needs a `type(` check.
					local rest = string.gsub(params or "", ":[^,)]+", "")
					if string.find(rest, ",") then
						t.expect(
							string.find(body, "type%("),
							`{path}: OnServerInvoke arguments are not type-checked`
						)
					end
				end
			end
		end
		t.expect(seen >= 2, `found {seen} OnServerInvoke handlers`)
	end)
end
