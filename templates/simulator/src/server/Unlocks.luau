--!strict
-- Unlocks (#1201): the server half of the achievement toasts. The 1 Hz player loop calls
-- check(); shared/Achievements decides what is new, and AchievementSync carries the save's
-- stamp map to that player only when it changed (never per frame, nothing client→server).
-- Each new feat logs AchievementUnlocked (its place in the list) and AchievementsEarned (the
-- running total), so retention can be tuned against them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Achievements = require(ReplicatedStorage.Simulator.Achievements)

local Unlocks = {}

local deps: any, tracker: any, sync: any = nil, nil, nil -- set by start()
local index: { [string]: number } = {}

-- Once, at server start: { config, remotes, analytics, open = Rules.isUnlocked-style }.
function Unlocks.start(d: any)
	deps, tracker = d, Achievements.tracker(d.config, d.open)
	for i, def in Achievements.list(d.config) do
		index[def.id] = i
	end
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = "AchievementSync", d.remotes
	sync = event
end

function Unlocks.check(player: Player, data: any)
	if not sync or not tracker or not data then
		return
	end
	local map, new = tracker.check(player, data, os.time())
	if not map then
		return
	end
	sync:FireClient(player, map, new)
	local earned = 0
	for _ in map do
		earned += 1
	end
	for _, id in new do
		deps.analytics.custom(player, "AchievementUnlocked", index[id] or 0)
		deps.analytics.custom(player, "AchievementsEarned", earned)
	end
end

function Unlocks.forget(player: Player)
	if tracker then
		tracker.forget(player)
	end
end

return Unlocks
