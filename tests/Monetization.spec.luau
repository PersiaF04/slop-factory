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

local function world()
	local saved, online = {}, {}
	local fake = FakeProfileStore(saved, {})
	local schema = SaveSchema.new({ version = 1, defaults = { currencies = { Coins = 0 } } })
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
	local marketplace = {
		PromptGamePassPurchaseFinished = signal(),
		UserOwnsGamePassAsync = function()
			return false
		end,
	}
	local spec =
		{ products = { { id = 5, name = "Pouch", grant = { currency = "Coins", amount = 250 } } } }
	Monetization.start({
		saves = saves,
		economy = Economy.new({ "Coins" }),
		catalogue = Catalogue.new(spec, { "Coins" }),
		players = players,
		marketplace = marketplace,
		decisions = { PurchaseGranted = "Granted", NotProcessedYet = "Retry" },
	})
	local player = { UserId = 7, Parent = "Players", Kick = function() end }
	online[7] = player
	return marketplace.ProcessReceipt, saves, player, saved, fake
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
end
