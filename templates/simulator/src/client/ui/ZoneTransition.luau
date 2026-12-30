--!strict
-- Zone transitions (#1142, change 11 of #1131): crossing an altitude band (shared/SkyBands)
-- plays the zone's ZoneCard, punches the FOV through env.camera as it lands and eases the
-- SkyGrade. A token owns the card: crossings meanwhile wait and only the latest band plays
-- next. Client-only look; nothing here touches rewards. A first read only sets the sky.
local SkyGrade = require("./SkyGrade")
local ZoneArrival = require("./ZoneArrival")
local ZoneCard = require("./ZoneCard")

local ZoneTransition = {}

ZoneTransition.PUNCH = 3 -- degrees of FOV kick as the card lands

export type Env = ZoneCard.Env & {
	camera: any, -- env.camera, the one CameraFx
	sky: any, -- shared/SkyBands
	config: any,
	lighting: any, -- Lighting, for SkyGrade
	position: () -> any?, -- the local root's position, nil while respawning
	pads: { [number]: any }?, -- SkyBands.pads: a hand-built map's landings, nil on the grid
	inRun: (() -> boolean)?, -- a minigame session plays no card: its flights cross bands
}

function ZoneTransition.new(env: Env)
	local card = ZoneCard.new(env)
	local sky, bands = env.sky, env.sky.list(env.config, env.pads)
	local grade = SkyGrade.new({
		motion = env.motion,
		lighting = env.lighting,
		Color3 = env.rbx.Color3,
		bands = bands,
		grade = sky.grade,
	})
	local shown: number? = nil -- the band the player is in (the latest one crossed)
	local token = 0 -- the transition that owns the card; 0 while idle

	-- First zone arrivals (#1756): the server fires ZoneArrival once per zone per save beside
	-- the teleport; the big name card is the other zone title this lane owns. In Lune (or a
	-- place without the remote) there is nothing to listen to.
	local remotes = if game
		then game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
		else nil
	local ev = remotes and remotes:FindFirstChild("ZoneArrival")
	if ev then
		local sub = table.clone(env :: any) -- the shared env, but place sits on the card slot
		sub.place = nil
		local arrival = ZoneArrival.new(sub)
		ev.OnClientEvent:Connect(function(zoneId: string)
			for _, zone in env.config.zones do
				if zone.id == zoneId then
					arrival.show(zone.name)
					break
				end
			end
		end)
	end

	local function play(i: number)
		token += 1
		local mine = token
		grade.to(i)
		local name, line = sky.card(bands[i])
		card.show(name, line, function() -- landed
			env.camera.punch(ZoneTransition.PUNCH)
		end, function()
			if mine ~= token then
				return
			end
			token = 0
			if shown and shown ~= i then -- crossed again meanwhile: the latest band only
				play(shown)
			end
		end)
	end

	local zt = {}
	-- Per frame (Heartbeat): cheap arithmetic, no remotes.
	function zt.step()
		-- A session crosses bands by design — the race tube and the disarm's park
		-- (#1902 R4 armed; #1915 the result's ride home). Suppress through "closed":
		-- the next read re-seeds the sky without a card.
		if env.inRun and env.inRun() then
			shown = nil
			return
		end
		local pos = env.position()
		if not pos then
			shown = nil -- respawning: the next read sets the sky without a card
			return
		end
		local i = sky.near(bands, pos, shown)
		if shown == nil then
			shown = i
			grade.to(i)
		elseif i ~= shown then
			shown = i
			if token == 0 then
				play(i)
			end
		end
	end
	zt.card = card
	return table.freeze(zt)
end

return table.freeze(ZoneTransition)
