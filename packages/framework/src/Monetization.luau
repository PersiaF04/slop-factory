--!strict
-- Server wiring for Robux purchases: ProcessReceipt through Receipts (grants via Economy,
-- confirmed by Saves) and game-pass ownership through Passes. Call once from the server.

local Catalogue = require("./Catalogue")
local Economy = require("./Economy")
local Passes = require("./Passes")
local Receipts = require("./Receipts")

export type Options = {
	saves: any,
	economy: Economy.Economy,
	catalogue: Catalogue.Catalogue,
	-- Injected in tests; the Roblox services and Enum by default.
	players: any?,
	marketplace: any?,
	decisions: any?,
}

local Monetization = {}

function Monetization.start(options: Options)
	local players = options.players or (game :: any):GetService("Players")
	local marketplace = options.marketplace or (game :: any):GetService("MarketplaceService")
	local decisions = options.decisions or (Enum :: any).ProductPurchaseDecision

	local passes = Passes.new(function(userId, passId)
		return marketplace:UserOwnsGamePassAsync(userId, passId)
	end)

	local process = Receipts.new({
		products = options.catalogue.products,
		getData = function(userId)
			local player = players:GetPlayerByUserId(userId)
			return player and options.saves.get(player)
		end,
		grant = function(userId, data, product)
			local delta =
				{ currency = product.grant.currency, amount = product.grant.amount, reason = "IAP" }
			return (options.economy:apply(players:GetPlayerByUserId(userId), data, delta))
		end,
		confirmSaved = function(userId, purchaseId)
			local player = players:GetPlayerByUserId(userId)
			return player ~= nil
				and options.saves.awaitSaved(player, function(saved)
					return saved ~= nil and table.find(saved._purchases or {}, purchaseId) ~= nil
				end)
		end,
	})

	marketplace.ProcessReceipt = function(receipt)
		return decisions[process(receipt)]
	end
	marketplace.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased then
			passes.markOwned(player, passId)
		end
	end)
	players.PlayerRemoving:Connect(passes.forget)
	return passes
end

return Monetization
