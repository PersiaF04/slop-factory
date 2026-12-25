-- Every committed game's real Robux products, pushed through Monetization.start with a fake
-- marketplace, saves and players: each currency product grants its spec amount exactly once.
-- Iterates games/, so a new game is covered automatically.
local Catalogue = require("../packages/framework/src/Catalogue")
local Economy = require("../packages/framework/src/Economy")
local FakeProfileStore = require("./FakeProfileStore")
local Monetization = require("../packages/framework/src/Monetization")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Saves = require("../packages/framework/src/Saves")
local Raid = require("../templates/fighter/src/shared/Raid")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
Raid.use(require("../packages/framework/src/Transform"))
local rules = {
	fighter = require("../templates/fighter/src/shared/Rules"),
	grow = require("../templates/grow/src/shared/Rules"),
	obby = require("../templates/obby/src/shared/Rules"),
	raise = require("../templates/raise/src/shared/Rules"),
}
-- Each template's sample game, the save fields an action product changes, and a save where it is refused.
local SAMPLES = {
	{ slug = "kettle-spirit-academy", kind = "fighter", watch = "transformedAt" },
	{ slug = "moonpetal-patch", kind = "grow", watch = "shop" },
	{ slug = "lantern-climb", kind = "obby", watch = "stage", refuse = "finish" },
	{ slug = "raise-a-puffling", kind = "raise", watch = "growth" },
}

local function encode(value: any): string
	return serde.encode("json", value)
end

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
-- player, the saved store and the fake ProfileStore.
local function world(config: any, real: any?)
	local currencies = config.currencies or {}
	local defaults = if real then real.defaults else { currencies = {} }
	for _, currency in currencies do
		defaults.currencies[currency] = 0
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
	-- Action products are covered by each template's own exactly-once tests; stub them here.
	local actions = if real then real.actions else {}
	for _, product in config.monetization.products or {} do
		if product.grant.action and not actions[product.grant.action] then
			actions[product.grant.action] = function()
				return true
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
				if grant.currency then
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

	t.test("every game's product and pass ids are unique within the game", function()
		for slug, config in configs() do
			local seen = {}
			for _, kind in { "products", "passes" } do
				for _, entry in config.monetization[kind] or {} do
					t.expect(not seen[entry.id], `{slug}: {kind} id {entry.id} is used twice`)
					seen[entry.id] = true
				end
			end
		end
	end)

	t.test("every sample game's action products apply once and never yield", function()
		for _, sample in SAMPLES do
			local config = require(`../games/{sample.slug}/Config`)
			local rule = rules[sample.kind]
			local clock = function()
				return 1000
			end
			local handlers = rule.actions(config, clock) -- obby ignores the clock
			local checked = 0
			for _, product in config.monetization.products or {} do
				local name = product.grant.action
				if name then
					checked += 1
					local label = `{sample.slug} {name}`
					local defaults = rule.defaults(config)
					local process, saves, player = world(
						config,
						{ defaults = defaults, actions = handlers }
					)
					local data = saves.get(player)
					local co = coroutine.create(handlers[name])
					local fresh = rule.defaults(config)
					t.expect(coroutine.resume(co, player, fresh, product), label)
					t.expect(coroutine.status(co) == "dead", `{label}: handler yielded`)
					local receipt = { PurchaseId = `{label}-1`, PlayerId = 7, ProductId = product.id }
					local before = encode(data[sample.watch])
					t.expect(process(receipt) == "Granted", `{label}: not granted`)
					local once = encode(data[sample.watch])
					t.expect(before ~= once, `{label}: save did not change`)
					t.expect(process(receipt) == "Granted", `{label}: repeat not acknowledged`)
					t.expect(encode(data[sample.watch]) == once, `{label}: applied twice`)
				end
			end
			t.expect(checked > 0, `{sample.slug}: no action products`)
		end
	end)

	t.test("an obby skip at the finish is refused and not marked granted", function()
		local config = require("../games/lantern-climb/Config")
		local defaults = rules.obby.defaults()
		defaults.stage = #config.stages + 1
		local process, saves, player = world(
			config,
			{ defaults = defaults, actions = rules.obby.actions(config) }
		)
		local data = saves.get(player)
		local product = config.monetization.products[1]
		for _, candidate in config.monetization.products do
			product = if candidate.grant.action == "skipStage" then candidate else product
		end
		local receipt = { PurchaseId = "finish-1", PlayerId = 7, ProductId = product.id }
		t.expect(process(receipt) == "Retry", "a refused skip was granted")
		t.expect(data.stage == #config.stages + 1, "the finished save moved")
		t.expect(table.find(data._purchases or {}, "finish-1") == nil, "marked granted")
	end)
end
