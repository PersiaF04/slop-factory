--!strict
-- RarePulls (#1186): the server half of the rare-pull banner. A toast-worthy pull goes to every
-- client on RewardToast (framework RewardFx.toast), throttled per player by PullBanner.allow so
-- an auto-hatching server can't flood clients, and each one sent logs RarePull analytics (its
-- rarity rank). The server picked the critter; the banner only shows it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PullBanner = require(ReplicatedStorage.Simulator.PullBanner)
local RewardFx = require(ReplicatedStorage.Framework.RewardFx)

local RarePulls = {}

local last: { [Player]: number } = {} -- each player's last throttled (rank-2) toast
Players.PlayerRemoving:Connect(function(player)
	last[player] = nil
end)

export type Deps = { remote: any, rarities: { { name: string } }, analytics: any }

-- Announces `toast` (Rules.hatchToast) for `player`; true when it went out.
function RarePulls.announce(deps: Deps, player: Player, toast: any): boolean
	local rank = RewardFx.rank(deps.rarities, toast.rarity)
	if not rank or not PullBanner.allow(last, player, rank, os.clock()) then
		return false
	end
	if not RewardFx.toast(deps.remote, deps.rarities, toast) then
		return false
	end
	deps.analytics.custom(player, "RarePull", rank)
	return true
end

return RarePulls
