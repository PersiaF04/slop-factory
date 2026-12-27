local Catalogue = require("../packages/framework/src/Catalogue")
local Economy = require("../packages/framework/src/Economy")
local FakeProfileStore = require("./FakeProfileStore")
local Monetization = require("../packages/framework/src/Monetization")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Saves = require("../packages/framework/src/Saves")

local function signal()
	return {
		Connect = function(self, fn)
			self.fire = fn
		end,
	}
end

local function world(onPurchase: any?)
	local saved, online = {}, {}
	local fake = FakeProfileStore(saved, {})
	local schema =
		SaveSchema.new({ version = 1, defaults = { currencies = { Coins = 0 }, stage = 1 } })
	local saves = Saves.new({
		profileStore = fake,
		storeName = "P",
		schema = schema,
		wait = function()
			return 1
		end,
	})
	local players = {
		PlayerRemoving = signal(),
		GetPlayerByUserId = function(_, id)
			return online[id]
		end,
	}
	local marketplace: any = {
		PromptGamePassPurchaseFinished = signal(),
		UserOwnsGamePassAsync = function()
			return false
		end,
	}
	local spec = {
		products = {
			{ id = 5, name = "Pouch", grant = { currency = "Coins", amount = 250 } },
			{ id = 6, name = "Skip Stage", grant = { action = "skip" } },
		},
		passes = { { id = 11, name = "VIP", price = 99, perk = {} } },
	}
	Monetization.start({
		saves = saves,
		economy = Economy.new({ "Coins" }),
		catalogue = Catalogue.new(spec, { "Coins" }),
		players = players,
		marketplace = marketplace,
		decisions = { PurchaseGranted = "Granted", NotProcessedYet = "Retry" },
		actions = {
			skip = function(_, data)
				data.stage += 1
				return true
			end,
		},
		onPurchase = onPurchase,
	})
	local player = { UserId = 7, Parent = "Players", Kick = function() end }
	online[7] = player
	return marketplace.ProcessReceipt, saves, player, saved, fake, marketplace
end

return function(t)
	t.test("grants once, after the purchase id is saved", function()
		local processReceipt, saves, player, saved = world()
		saves.load(player)
		local receipt = { PurchaseId = "r1", PlayerId = 7, ProductId = 5 }
		t.expect(processReceipt(receipt) == "Granted" and processReceipt(receipt) == "Granted")
		t.expect(saves.get(player).currencies.Coins == 250, "granted once")
		t.expect(saved.Player_7._purchases[1] == "r1" and saved.Player_7.currencies.Coins == 250)
	end)

	t.test("unsaved grants are retried without granting twice", function()
		local processReceipt, saves, player, saved, fake = world()
		saves.load(player)
		fake.saveFails = true
		local receipt = { PurchaseId = "r2", PlayerId = 7, ProductId = 5 }
		t.expect(processReceipt(receipt) == "Retry", "save never confirmed")
		fake.saveFails = false
		t.expect(processReceipt(receipt) == "Granted" and saved.Player_7.currencies.Coins == 250)
		t.expect(
			processReceipt({ PurchaseId = "r3", PlayerId = 7, ProductId = 404 }) == "Retry",
			"unknown"
		)
	end)

	t.test("action products run their handler exactly once", function()
		local processReceipt, saves, player, saved = world()
		saves.load(player)
		local receipt = { PurchaseId = "s1", PlayerId = 7, ProductId = 6 }
		t.expect(processReceipt(receipt) == "Granted" and processReceipt(receipt) == "Granted")
		t.expect(saves.get(player).stage == 2 and saved.Player_7.stage == 2, "skipped once")
	end)

	t.test("onPurchase reports each granted receipt and bought pass once (#1184)", function()
		local bought = {}
		local processReceipt, saves, player, _, fake, marketplace = world(function(_, entry)
			table.insert(bought, entry.name)
		end)
		saves.load(player)
		fake.saveFails = true
		local receipt = { PurchaseId = "a1", PlayerId = 7, ProductId = 5 }
		t.expect(processReceipt(receipt) == "Retry", "granted, not yet saved")
		fake.saveFails = false
		t.expect(processReceipt(receipt) == "Granted", "confirmed on the retry")
		marketplace.PromptGamePassPurchaseFinished.fire(player, 11, true)
		marketplace.PromptGamePassPurchaseFinished.fire(player, 11, false)
		t.expect(table.concat(bought, ",") == "Pouch,VIP", table.concat(bought, ","))
	end)

	t.test("action products need a handler and a valid action", function()
		local spec = { products = { { id = 9, name = "Mystery", grant = { action = "nope" } } } }
		t.expect(not pcall(Monetization.start, {
			saves = {},
			economy = Economy.new({}),
			catalogue = Catalogue.new(spec, {}),
			players = {},
			marketplace = {},
			decisions = {},
		}))
		t.expect(
			not pcall(
				Catalogue.new,
				{ products = { { id = 9, name = "X", grant = { action = 1 } } } },
				{}
			)
		)
	end)
end
