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
	-- Handlers for action products: must not yield, return true once applied to `data`.
	actions: { [string]: (player: any, data: any, product: any) -> boolean }?,
	-- Called once per granted product receipt and per bought pass with its Catalogue entry
	-- (name, price), for purchase analytics. Must not yield.
	onPurchase: ((player: any, entry: any) -> ())?,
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

	local actions: { [string]: (any, any, any) -> boolean } = options.actions or {}
	for id, product in options.catalogue.products do
		local action = product.grant.action
		assert(action == nil or actions[action], `product {id}: no handler for action {action}`)
	end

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
			local player, action = players:GetPlayerByUserId(userId), product.grant.action
			local delta =
				{ currency = product.grant.currency, amount = product.grant.amount, reason = "IAP" }
			local ok = if action
				then actions[action](player, data, product)
				else (options.economy:apply(player, data, delta))
			if ok and options.onPurchase then
				options.onPurchase(player, product)
			end
			return ok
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
			local pass = options.catalogue.passes[passId]
			if pass and options.onPurchase then
				options.onPurchase(player, pass)
			end
		end
	end)
	players.PlayerRemoving:Connect(passes.forget)
	return passes
end

return Monetization
