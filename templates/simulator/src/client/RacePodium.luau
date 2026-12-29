--!strict
-- RacePodium (#1756 R-PODIUM): 3-tier finish podium near the course end + skippable CutscenePath shot on "result".
-- shared lives in ReplicatedStorage in game, beside client/ in Lune (CrossRequire)
local CutscenePath = if game
	then require(game:GetService("ReplicatedStorage").Simulator.CutscenePath)
	else require("../shared/CutscenePath")

local RacePodium = {}

RacePodium.TEXT = table.freeze({ podium = "Podium!", tier = "%s %s", bot = "%s (Bot)" })
RacePodium.TIERS = table.freeze({
	{ x = 0, h = 6, color = "premium", place = "1st" },
	{ x = -7, h = 4, color = "sky", place = "2nd" },
	{ x = 7, h = 2.5, color = "accent", place = "3rd" },
})

function RacePodium.path(at: { x: number, y: number, z: number, box: any? }): any -- CutscenePath.V3
	local e0 = { x = at.x, y = at.y + 16, z = at.z + 34 }
	local e1 = { x = at.x, y = at.y + 9, z = at.z + 20 }
	local l1 = { x = at.x, y = at.y + 4, z = at.z }
	return CutscenePath.path("race_podium", {
		{ eye = e0, look = at },
		{ eye = e1, look = l1, caption = RacePodium.TEXT.podium },
	}, { 0, 1.4 })
end

function RacePodium.mount(env: any, remotes: any, pad: BasePart)
	local Sim = game:GetService("ReplicatedStorage").Simulator
	local S, Tracks, Theme = require(Sim.RaceTrack), require(Sim.RaceTracks), require(Sim.Theme)
	local player, rbx = require(script.Parent.ui.CutscenePlayer).new(env), env.rbx
	local v, U2, c3 = rbx.Vector3.new, rbx.UDim2, rbx.Color3.fromHex
	local fin, folder, labels = S.checkpoint(Tracks[1], 1), rbx.Instance.new("Folder"), {}
	local base = (S.origin(pad, rbx.CFrame) * v(fin.x, fin.y, fin.z)) + v(0, -10, 28)
	folder.Name, folder.Parent = "RacePodium", workspace
	local function part(name: string, size: any, pos: any, color: string)
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.Size, p.Position = name, true, false, size, pos
		p.Color, p.Parent = c3(Theme.base[color]), folder
		return p
	end
	for i, tier in RacePodium.TIERS do
		part(`Tier{i}`, v(6, tier.h, 6), base + v(tier.x, tier.h / 2, 0), tier.color)
		local fig = part(`Racer{i}`, v(2.5, 4.5, 1.5), base + v(tier.x, tier.h + 2.25, 0), "paper")
		local tag = rbx.Instance.new("BillboardGui")
		tag.Size, tag.StudsOffset, tag.AlwaysOnTop = U2.fromScale(6, 1.4), v(0, 3.5, 0), true
		tag.Parent = fig
		local lbl = rbx.Instance.new("TextLabel")
		lbl.Size, lbl.BackgroundColor3, lbl.TextColor3 =
			U2.fromScale(1, 1), c3(Theme.base.paper), c3(Theme.base.ink)
		lbl.FontFace = Theme.font("label", rbx.Font, rbx.Enum)
		lbl.TextSize, lbl.Text, lbl.Parent, labels[i] =
			Theme.size("label", true), tier.place, tag, lbl
	end
	local shown, T = false, RacePodium.TEXT
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		if state.phase ~= "result" or not state.result or shown then
			shown = state.phase == "result" and shown
			return
		end
		shown = true
		local list, gl = state.result.standings, env.layers.get("Game")
		for i, tier in RacePodium.TIERS do
			local e = list and list[i]
			local who = e and (if e.bot then string.format(T.bot, e.name) else e.name)
			labels[i].Text = if who then string.format(T.tier, tier.place, who) else tier.place
		end
		local p = if gl:IsA("LayerCollector") then "Enabled" else "Visible"
		local done = function()
			(gl :: any)[p] = true
		end
		if player.play(RacePodium.path({ x = base.X, y = base.Y, z = base.Z }) :: any, done) then
			(gl :: any)[p] = false
		end
	end)
end

return RacePodium
