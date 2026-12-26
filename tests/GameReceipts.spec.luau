-- Every committed game's real Robux products, pushed through Monetization.start with a fake
-- marketplace, saves and players: each currency product grants its spec amount exactly once.
-- Iterates games/, so a new game is covered automatically.
local Catalogue = require("../packages/framework/src/Catalogue")
local Economy = require("../packages/framework/src/Economy")
local FakeProfileStore = require("./FakeProfileStore")
local Monetization = require("../packages/framework/src/Monetization")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Saves = require("../packages/framework/src/Saves")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

require("../templates/fighter/src/shared/Raid").use(require("../packages/framework/src/Transform"))

local function signal()
	return {
		Connect = function(self, fn)
			self.fire = fn
		end,
	}
end

local function configs(): { [string]: any }
	local found = {}
	for _, slug in fs.readDir("games") do
		if fs.isFile(`games/{slug}/Config.luau`) then
			found[slug] = require(`../games/{slug}/Config`)
		end
	end
	return found
end

-- A fake server running the game's monetization: returns ProcessReceipt, saves, the online
-- player, the saved store and the fake ProfileStore. `actions` and `defaults` default to stubs.
local function world(config: any, actions: any?, defaults: any?)
	local currencies = config.currencies or {}
	if not defaults then
		defaults = { currencies = {} }
		for _, currency in currencies do
			defaults.currencies[currency] = 0
		end
	end
	local saved, online = {}, {}
	local fake = FakeProfileStore(saved, {})
	local saves = Saves.new({
		profileStore = fake,
		storeName = "P",
		schema = SaveSchema.new({ version = 1, defaults = defaults }),
		wait = function()
			return 1
		end,
	})
	if not actions then
		actions = {}
		for _, product in config.monetization.products or {} do
			if product.grant.action then
				actions[product.grant.action] = function()
					return true
				end
			end
		end
	end
	local marketplace = {
		PromptGamePassPurchaseFinished = signal(),
		UserOwnsGamePassAsync = function()
			return false
		end,
	}
	Monetization.start({
		saves = saves,
		economy = Economy.new(currencies),
		catalogue = Catalogue.new(config.monetization, currencies),
		players = {
			PlayerRemoving = signal(),
			GetPlayerByUserId = function(_, id)
				return online[id]
			end,
		},
		marketplace = marketplace,
		decisions = { PurchaseGranted = "Granted", NotProcessedYet = "Retry" },
		actions = actions,
	})
	local player = { UserId = 7, Parent = "Players", Kick = function() end }
	online[7] = player
	saves.load(player)
	return marketplace.ProcessReceipt, saves, player, saved, fake
end

return function(t)
	t.test("every game's currency products grant once, after the save", function()
		local checked = 0
		for slug, config in configs() do
			for _, product in config.monetization.products or {} do
				local grant = product.grant
				if grant.currency and product.id ~= 0 then -- id 0: not on Roblox yet
					checked += 1
					local label = `{slug} product {product.id}`
					local receipt =
						{ PurchaseId = `{slug}-1`, PlayerId = 7, ProductId = product.id }
					local process, saves, player, saved = world(config)
					t.expect(process(receipt) == "Granted", `{label}: first receipt not granted`)
					t.expect(process(receipt) == "Granted", `{label}: repeat not acknowledged`)
					local balance = saves.get(player).currencies[grant.currency]
					t.expect(
						balance == grant.amount,
						`{label}: balance {balance}, want {grant.amount}`
					)
					t.expect(saved.Player_7.currencies[grant.currency] == grant.amount, label)
					-- A grant whose save fails is retried later without granting twice.
					local retry, retrySaves, retryPlayer, _, fake = world(config)
					fake.saveFails = true
					t.expect(retry(receipt) == "Retry", `{label}: granted before the save`)
					fake.saveFails = false
					t.expect(retry(receipt) == "Granted", `{label}: retry not granted`)
					local after = retrySaves.get(retryPlayer).currencies[grant.currency]
					t.expect(after == grant.amount, `{label}: retried balance {after}`)
				end
			end
		end
		t.expect(checked > 0, "no currency products found in games/")
	end)

	-- Runs `fn` where a yield errors (inside a metamethod), so a handler that yields fails.
	local function noYield(fn)
		return function(...)
			local args = table.pack(...)
			return setmetatable({}, {
				__index = function()
					return fn(table.unpack(args, 1, args.n))
				end,
			}).result
		end
	end

	-- Templates with action products, and the shared module with their pure `actions` table.
	local WIRED = {
		fighter = "Raid",
		grow = "Rules",
		obby = "Rules",
		raise = "Rules",
		rng = "Rules",
		rpg = "Rules",
		simulator = "Rules",
		tame = "Rules",
	}

	t.test("no template server builds its action handlers inline", function()
		for _, template in fs.readDir("templates") do
			local path = `templates/{template}/src/server/init.server.luau`
			local server = if fs.isFile(path) then fs.readFile(path) else ""
			t.expect(not string.find(server, "actions = {", 1, true), `{path}: inline actions`)
			local config = require(`../templates/{template}/src/shared/Config`)
			for _, product in config.monetization.products or {} do
				t.expect(
					not product.grant.action or WIRED[template],
					`{template} sells action {product.grant.action} without a pure actions table`
				)
			end
		end
	end)

	t.test("every game's action products apply once, through the template's Rules", function()
		local checked = 0
		local all = configs()
		all["rpg template"] = require("../templates/rpg/src/shared/Config") -- no rpg sample yet
		for slug, config in all do
			local kit = WIRED[config.template]
			if not kit then
				continue
			end
			local Kit = require(`../templates/{config.template}/src/shared/{kit}`)
			local Rules = require(`../templates/{config.template}/src/shared/Rules`)
			for _, product in config.monetization.products or {} do
				local action = product.grant.action
				if action and product.id ~= 0 then -- id 0: not on Roblox yet
					checked += 1
					local label = `{slug} {action}`
					t.expect(Kit.actions, `{config.template} has no {kit}.actions`)
					local actions = Kit.actions(config, function()
						return 1000
					end)
					t.expect(actions[action], `{label}: no handler`)
					actions[action] = noYield(actions[action])
					local process, saves, player = world(config, actions, Rules.defaults(config))
					local before = serde.encode("json", saves.get(player))
					local receipt =
						{ PurchaseId = `{slug}-a`, PlayerId = 7, ProductId = product.id }
					t.expect(process(receipt) == "Granted", `{label}: not granted`)
					local once = serde.encode("json", saves.get(player))
					t.expect(once ~= before, `{label}: the save did not change`)
					t.expect(process(receipt) == "Granted", `{label}: repeat not acknowledged`)
					local twice = serde.encode("json", saves.get(player))
					t.expect(twice == once, `{label}: the repeat changed the save again`)
				end
			end
		end
		t.expect(checked >= 9, `only {checked} action products found`)
	end)

	t.test(
		"a refused action (obby skip at the finish) retries and is not marked granted",
		function()
			local config = require("../games/lantern-climb/Config")
			local Rules = require("../templates/obby/src/shared/Rules")
			local process, saves, player = world(config, Rules.actions(config), Rules.defaults())
			saves.get(player).stage = #config.stages + 1 -- past the last stage: the finish
			local receipt = { PurchaseId = "finish", PlayerId = 7, ProductId = 11 }
			t.expect(process(receipt) == "Retry" and process(receipt) == "Retry")
			t.expect(not table.find(saves.get(player)._purchases or {}, "finish"))
		end
	)

	-- id 0 marks an entry not created on Roblox yet (Catalogue leaves it out); it may repeat.
	t.test("every game's product and pass ids are unique within the game", function()
		for slug, config in configs() do
			local seen = {}
			for _, kind in { "products", "passes" } do
				for _, entry in config.monetization[kind] or {} do
					t.expect(
						entry.id == 0 or not seen[entry.id],
						`{slug}: {kind} id {entry.id} is used twice`
					)
					seen[entry.id] = true
				end
			end
		end
	end)

	t.test("docs/receipts.md covers the receipt flow and action products (#436)", function()
		local page = fs.readFile("docs/receipts.md")
		for _, phrase in
			{
				"ProcessReceipt",
				"PurchaseGranted",
				"NotProcessedYet",
				"exactly once",
				"Rules.actions",
				"grant: { action }",
			}
		do
			t.expect(string.find(page, phrase, 1, true) ~= nil, `docs/receipts.md lacks "{phrase}"`)
		end
	end)
end
