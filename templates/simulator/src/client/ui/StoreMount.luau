--!strict
-- StoreMount (#1184): mounts the Robux store page (StorePage) in the Perks card with the live
-- Roblox services: Roblox's own purchase prompt on a tap, pass-ownership checks (pcall, retried
-- with backoff) and Owned the moment Roblox reports a pass bought. Display only: the server's
-- Monetization and receipts grant every purchase.
--   local page = require(script.ui.StoreMount).mount(perksList, motion, Device.read().smallScreen)

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StorePage = require(script.Parent.StorePage)

local StoreMount = {}

StoreMount.TRIES = 3 -- ownership lookups per pass before it shows as not owned
StoreMount.BACKOFF = 2 -- seconds before the first retry, doubling after

function StoreMount.mount(list: Instance, motion: any, phone: boolean): any
	local shared = ReplicatedStorage:WaitForChild("Simulator")
	local Store = require(shared:WaitForChild("Store")) :: any
	local Rules = require(shared:WaitForChild("Rules")) :: any
	local player = Players.LocalPlayer
	local env = {
		rbx = {
			Instance = Instance,
			UDim2 = UDim2,
			UDim = UDim,
			Vector2 = Vector2,
			Color3 = Color3,
			ColorSequence = ColorSequence,
			Enum = Enum,
			Font = Font,
		},
		theme = require(shared:WaitForChild("Theme")),
		motion = motion,
		store = Store,
		phone = phone,
		config = require(shared:WaitForChild("Config")),
		emblems = require(shared:WaitForChild("Emblems")),
		shows = Rules.shopShows,
	}
	local page = StorePage.mount(env :: any, {
		list = list,
		prompt = function(e: any)
			if e.kind == "pass" then
				MarketplaceService:PromptGamePassPurchase(player, e.id)
			else
				MarketplaceService:PromptProductPurchase(player, e.id)
			end
		end,
		on = function(button: any, signal: string, fn: () -> ())
			return button[signal]:Connect(fn)
		end,
	})

	-- Which passes are owned: a failed lookup retries, then leaves the pass buyable (Roblox's
	-- prompt says "already owned" if it is), so an outage never shows a false Owned.
	task.spawn(function()
		for _, e in Store.entries(env.config) do
			if e.kind ~= "pass" or not e.live then
				continue
			end
			for try = 1, StoreMount.TRIES do
				local ok, owns = pcall(
					MarketplaceService.UserOwnsGamePassAsync,
					MarketplaceService,
					player.UserId,
					e.id
				)
				if ok then
					page.setOwned(e.id, owns == true)
					break
				elseif try < StoreMount.TRIES then
					task.wait(StoreMount.BACKOFF * 2 ^ (try - 1))
				end
			end
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, passId, bought)
		if who == player and bought then
			page.setOwned(passId, true)
		end
	end)
	return page
end

return table.freeze(StoreMount)
