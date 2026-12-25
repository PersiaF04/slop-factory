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
local function world(config: any)
	local currencies = config.currencies or {}
	local defaults = { currencies = {} }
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
	local actions = {}
	for _, product in config.monetization.products or {} do
		if product.grant.action then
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
end
