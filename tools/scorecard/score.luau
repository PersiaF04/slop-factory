--!strict
-- Template scorecard (#295): pass or fail per bar item per template. An item with no
-- measuring tool yet fails and names the tool it waits on: unmeasured is never a pass.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Benchmarks = require("../../tests/Benchmarks")
local GameFeel = require("../../tests/GameFeel")
local Ladder = require("../factory/ladder")
local Sim = require("../sim/sim")
local Harness = require("../../tests/playtest/Harness")
local Fit = require("../../packages/framework/src/device/Fit")
local JoinOpen = require("../../tests/device/JoinOpen")
local Placement = require("../../tests/device/Placement")
local Rules = require("../../tests/device/Rules")

local FRAMEWORK = {}
for _, module in
	{ "Collectibles", "Economy", "Inventory", "Multipliers", "Odds", "Playtest", "Rebirth" }
do
	FRAMEWORK[module] = require(`../../packages/framework/src/{module}`)
end

export type Result = { ok: boolean, note: string }
export type Row = { name: string, results: { [string]: Result } }

-- Per `Score.all` run: the bot playtest, the joined client source and the golden game of a
-- template are stable while one run scores it, but several bar items need them — the run
-- memoizes each once instead of re-playing or re-reading per item (#1756). Boxes keep nils.
type Cache = { bot: { [string]: any }, client: { [string]: any }, golden: { [string]: any } }
type Check = (name: string, source: string, cache: Cache?) -> Result

local Score = {}

local function cached(map: any, key: string, fn: () -> any): any
	local box = map[key]
	if box == nil then
		box = { fn() }
		map[key] = box
	end
	return box[1]
end

-- Does the template wire this framework or template module (a lowercase word: mention it)?
local function has(source: string, what: string): boolean
	if string.lower(what) == what then
		return string.find(string.lower(source), what, 1, true) ~= nil
	end
	return string.find(source, `%.{what}%f[%W]`) ~= nil
end

-- The template's new-player bot playtest metrics (tests/playtest), or nil with no bot.
local function botMetrics(name: string, cache: Cache?): any
	if cache then
		return cached(cache.bot, name, function()
			return botMetrics(name)
		end)
	end
	if not fs.isFile(`tests/playtest/{name}.luau`) then
		return nil
	end
	local shared = `../../templates/{name}/src/shared`
	return Harness.metrics(FRAMEWORK, {
		Config = require(`{shared}/Config`),
		Rules = require(`{shared}/Rules`),
		Meta = fs.isFile(`templates/{name}/src/shared/Meta.luau`) and require(`{shared}/Meta`),
		Sim = fs.isFile(`templates/{name}/src/shared/Sim.luau`) and require(`{shared}/Sim`),
		Bot = require(`../../tests/playtest/{name}`),
	})
end

-- The template's joined client source (tests/GameFeel), cached across items of a run.
local function clientOf(name: string, cache: Cache?): string
	return if cache
		then cached(cache.client, name, function()
			return GameFeel.client(name)
		end)
		else GameFeel.client(name)
end

-- The new-player bot's bar failures (tests/playtest) that start with `prefix`.
local function playtest(prefix: string): Check
	return function(name, _, cache)
		local metrics = botMetrics(name, cache)
		if not metrics then
			return { ok = false, note = `not measured: no tests/playtest/{name}.luau bot` }
		end
		local failures = FRAMEWORK.Playtest.check(metrics)
		local mine = {}
		for _, line in failures do
			if string.sub(line, 1, #prefix) == prefix then
				table.insert(mine, line)
			end
		end
		return {
			ok = #mine == 0,
			note = if #mine == 0 then "bot within the bar" else table.concat(mine, "; "),
		}
	end
end

-- Passes when the template wires every one (mode "all") or at least one (mode "any") of list.
-- An entry "A/B" is wired by either name.
local function wires(mode: string, list: { string }): Check
	return function(_, source)
		local found, gaps = {}, {}
		for _, what in list do
			local wired = false
			for name in string.gmatch(what, "[^/]+") do
				wired = wired or has(source, name)
			end
			table.insert(if wired then found else gaps, what)
		end
		if mode == "all" then
			return {
				ok = #gaps == 0,
				note = if #gaps == 0 then "wired" else `lacks {table.concat(gaps, ", ")}`,
			}
		end
		return {
			ok = #found > 0,
			note = if #found > 0
				then table.concat(found, ", ")
				else `none of {table.concat(list, ", ")}`,
		}
	end
end

local wiredMoney = wires("all", { "Monetization", "Catalogue" })

Score.ITEMS = {
	{ key = "timeToFun", title = "Time to fun", check = playtest("first ") },
	{ key = "goals", title = "Session goals", check = playtest("no next goal") },
	{
		key = "curve",
		title = "Progression curve",
		check = function(name, _, cache)
			local golden = Score.golden(name, cache)
			if not Sim.MODELS[name] then
				return { ok = false, note = `not measured: no tools/sim/models/{name}.luau` }
			elseif not golden then
				return { ok = false, note = "not measured: no golden game in games/" }
			end
			local _, breaks = Sim.spec(fs.readFile(`games/{golden}/spec.yaml`), 7)
			local first = `{golden}: {#breaks} breaks, first {breaks[1]}`
			return {
				ok = #breaks == 0,
				note = if #breaks == 0 then `{golden}: 7 days, no breaks` else first,
			}
		end,
	},
	{
		key = "hooks",
		title = "Return hooks",
		-- Framework LiveOps (#333) runs the daily streak and the live-config events.
		check = wires("all", { "DailyStreak/LiveOps", "LiveEvents/LiveOps", "offline" }),
	},
	{
		key = "social",
		title = "Social pull",
		check = wires("any", { "Trades", "Visits", "Leaderboards", "Raid", "Party" }),
	},
	{
		key = "feel",
		title = "Game feel",
		check = function(name, _, cache)
			local clientSource = clientOf(name, cache)
			local gaps = GameFeel.missing(clientSource, GameFeel.CORE[name] or { "core actions" })
			if #gaps > 0 then
				return { ok = false, note = `no feedback for {table.concat(gaps, ", ")}` }
			end
			-- The comedy block's funny fails must be visible in play: the bot hits one and the
			-- client plays it with Feedback's "fail" kind.
			local metrics = botMetrics(name, cache)
			if not metrics or not metrics.fails then
				return {
					ok = false,
					note = "core actions have feedback; funny fails not measured (#295 part 2)",
				}
			elseif metrics.fails == 0 then
				return { ok = false, note = "core actions have feedback; the bot hit no funny fail" }
			elseif not string.find(clientSource, '"fail"', 1, true) then
				return { ok = false, note = "funny fails happen but the client never plays them" }
			end
			return { ok = true, note = `core actions and {metrics.fails} funny fails have feedback` }
		end,
	},
	{
		key = "money",
		title = "Monetisation",
		check = function(name, source, cache)
			local wired, golden = wiredMoney(name, source), Score.golden(name, cache)
			if not golden then
				return { ok = false, note = `{wired.note}; no golden game to price` }
			end
			local spec = serde.decode("yaml", fs.readFile(`games/{golden}/spec.yaml`))
			local off = Score.offLadder(spec.monetization)
			return {
				ok = wired.ok and #off == 0,
				note = if #off == 0
					then `{wired.note}; priced on the ladder`
					else `{wired.note}; {off[1]}`,
			}
		end,
	},
	{
		key = "benchmark",
		title = "Genre benchmark",
		check = function(name)
			if not fs.isFile(`docs/benchmarks/{name}.yaml`) then
				return { ok = false, note = `no docs/benchmarks/{name}.yaml (#295 part 4)` }
			end
			local cover = Benchmarks.coverage(name)
			local open = table.clone(cover.gaps)
			table.move(cover.missing, 1, #cover.missing, #open + 1, open)
			local total = #cover.covered + #open
			local note = `{#cover.covered}/{total} mechanics`
			return {
				ok = #open == 0,
				note = if #open == 0 then note else `{note}; lacks {table.concat(open, ", ")}`,
			}
		end,
	},
	{
		key = "devices",
		title = "Devices",
		check = function(name, _, cache)
			local path = `templates/{name}/src/shared/Slots.luau`
			if not fs.isFile(path) then
				return { ok = false, note = `not measured: no {path} slots for the layout check` }
			end
			local r = Score.devices(
				clientOf(name, cache),
				require(`../../{path}`) :: any,
				Score.orientation(name)
			)
			local allow = Score.HUD_ALLOW[name]
			if not r.ok and allow then
				return { ok = true, note = `#746 allow-list ({allow}): {r.note}` }
			end
			return r
		end,
	},
} :: { { key: string, title: string, check: Check } }

-- #746 HUD gate: templates not yet up to it, with the lane issue that lifts them. MAY
-- ONLY SHRINK: tests/HudGate.spec fails when a listed template starts passing, so its
-- lane removes it; nothing is ever added. A missing Slots.luau stays a hard fail.
Score.HUD_ALLOW = {}

-- Devices: the device rules (#115) on the client, its ScreenGui in the safe area, every HUD
-- element placed through a src/shared/Slots.luau slot, and those slots laid out by device/Fit
-- on every screen with no overlap or clipped text, 44 pt touch targets, and no menu panel
-- opening on join (#746).
function Score.devicesFindings(
	client: string,
	slots: { [string]: Fit.Slot },
	orientation: string?
): { string }
	local findings = Placement.check(client)
	for _, f in Rules.check("client", client) do
		table.insert(findings, `line {f.line}: {f.message}`)
	end
	local fit = Fit.audit(slots, orientation)
	table.move(fit, 1, #fit, #findings + 1, findings)
	local open = JoinOpen.check(client)
	table.move(open, 1, #open, #findings + 1, findings)
	return findings
end

function Score.devices(client: string, slots: { [string]: Fit.Slot }, orientation: string?): Result
	local findings = Score.devicesFindings(client, slots, orientation)
	if #findings == 0 then
		return { ok = true, note = "device rules; fits every screen; panels closed on join" }
	end
	return { ok = false, note = `{#findings} layout findings, first {findings[1]}` }
end

-- A template's locked orientation (its shared/Orientation, e.g. "landscape"), or nil for any.
function Score.orientation(name: string): string?
	local lock = `templates/{name}/src/shared/Orientation.luau`
	return if fs.isFile(lock) then require(`../../{lock}`) :: any else nil
end

-- The #746 gate findings for a template: its Slots.luau missing, or its client and slots
-- failing the devices check. The devices item and tests/HudGate.spec both read this.
function Score.hudFindings(name: string): { string }
	local path = `templates/{name}/src/shared/Slots.luau`
	if not fs.isFile(path) then
		return { `not measured: no {path} slots for the layout check` }
	end
	return Score.devicesFindings(
		GameFeel.client(name),
		require(`../../{path}`) :: any,
		Score.orientation(name)
	)
end

-- Spec passes and products with no price, or off the price ladder (tools/factory/ladder.luau)
-- without a reason.
function Score.offLadder(monetization: any): { string }
	local off = {}
	for _, kind in { "passes", "products" } do
		for _, entry in monetization[kind] or {} do
			if entry.price == nil then
				table.insert(off, `{entry.name} has no price`)
			end
		end
	end
	for _, f in Ladder.off(monetization) do
		table.insert(off, `{f.name} at R${f.price} is off the {Ladder.TEXT} ladder`)
	end
	return off
end

-- The template's golden sample game: the first game folder whose spec names it.
function Score.golden(name: string, cache: Cache?): string?
	if cache then
		return cached(cache.golden, name, function()
			return Score.golden(name)
		end)
	end
	local games = fs.readDir("games")
	table.sort(games)
	for _, game in games do
		local path = `games/{game}/spec.yaml`
		if fs.isFile(path) and serde.decode("yaml", fs.readFile(path)).template == name then
			return game
		end
	end
	return nil
end

-- All Luau source under a template folder, files in sorted order.
function Score.source(dir: string): string
	local names, parts = fs.readDir(dir), {}
	table.sort(names)
	for _, name in names do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			table.insert(parts, Score.source(path))
		elseif string.match(name, "%.luau$") then
			table.insert(parts, fs.readFile(path))
		end
	end
	return table.concat(parts, "\n")
end

function Score.all(root: string): { Row }
	local names, rows = fs.readDir(root), {}
	local cache = { bot = {}, client = {}, golden = {} }
	table.sort(names)
	for _, name in names do
		local source, results = Score.source(`{root}/{name}`), {}
		for _, item in Score.ITEMS do
			results[item.key] = item.check(name, source, cache)
		end
		table.insert(rows, { name = name, results = results })
	end
	return rows
end

-- docs/scorecard.md: one row per template, one column per bar item.
function Score.markdown(rows: { Row }): string
	local head, rule = { "Template" }, { "---" }
	for _, item in Score.ITEMS do
		table.insert(head, item.title)
		table.insert(rule, "---")
	end
	local lines = {
		"# Template scorecard\n",
		"Generated by `lune run tools/scorecard`; do not edit. The bar is #295. Unmeasured items fail.\n",
		`| {table.concat(head, " | ")} |`,
		`| {table.concat(rule, " | ")} |`,
	}
	for _, row in rows do
		local cells = { `\`{row.name}\`` }
		for _, item in Score.ITEMS do
			local r = row.results[item.key]
			table.insert(cells, `{if r.ok then "pass" else "FAIL"}: {r.note}`)
		end
		table.insert(lines, `| {table.concat(cells, " | ")} |`)
	end
	return table.concat(lines, "\n") .. "\n"
end

return Score
