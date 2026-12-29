--!strict
-- Cutscenes (#1215): the server half of the camera cutscenes. A client reports a cutscene it
-- played or skipped. The server saves its id in data.cutscenes, so it never plays again on any
-- server, and stamps `Cutscene_<id>` on that player. Nothing is paid: the report is an intent,
-- checked against the known ids and rate limited by `remote`. Where the hub and each zone's
-- island are goes out once as workspace attributes (`CutsceneAt_<zone id>`), so a client can fly
-- the camera there before the island has streamed in.
local Cutscenes = {}

Cutscenes.TRIES = 30 -- the map's markers load in the background: look this many times,
Cutscenes.WAIT = 2 -- this many seconds apart

local ids: { string } = {}

export type Deps = {
	ids: { string }, -- shared/CutscenePath.ids(Config)
	zones: { { id: string } },
	remote: (name: string, schema: { any }, handler: (any, any, ...any) -> ()) -> (),
	analytics: any,
	at: (index: number) -> any?, -- a zone's landing CFrame, or nil while the map loads
	box: ((index: number) -> { centre: any, size: any, top: number }?)?, -- the zone's bounds
	world: any, -- workspace
	spawn: (() -> ()) -> (),
	wait: (seconds: number) -> (),
}

-- Once, at server start.
function Cutscenes.start(d: Deps)
	ids = d.ids
	d.remote(
		"CutsceneSeen",
		{ `enum({table.concat(ids, "|")})`, "boolean" },
		function(player, data, id, skipped)
			data.cutscenes = data.cutscenes or {}
			if data.cutscenes[id] then
				return -- once per save: a repeat report changes nothing
			end
			data.cutscenes[id] = true
			player:SetAttribute(`Cutscene_{id}`, true)
			d.analytics.custom(
				player,
				if skipped then "CutsceneSkipped" else "CutsceneWatched",
				table.find(ids, id)
			)
		end
	)
	d.spawn(function()
		for _ = 1, Cutscenes.TRIES do
			local missing = 0
			for index, zone in d.zones do
				local name = `CutsceneAt_{zone.id}`
				if d.world:GetAttribute(name) == nil then
					local ok, at = pcall(d.at, index)
					if ok and at then
						d.world:SetAttribute(name, at.Position)
						local box = d.box and d.box(index)
						if box then -- the island's bounds: parked eyes frame it from outside
							d.world:SetAttribute(`CutsceneTop_{zone.id}`, box.top)
							d.world:SetAttribute(`CutsceneCentre_{zone.id}`, box.centre)
							d.world:SetAttribute(`CutsceneSize_{zone.id}`, box.size)
						end
					else
						missing += 1
					end
				end
			end
			if missing == 0 then
				return
			end
			d.wait(Cutscenes.WAIT)
		end
	end)
end

-- On join: stamp the cutscenes this save has seen. A returning player (any progress) counts as
-- having seen the intro, so a veteran's first join after this update is not a tour of the hub.
function Cutscenes.publish(player: any, data: any, returning: boolean)
	data.cutscenes = data.cutscenes or {}
	if returning then
		data.cutscenes.intro = true
	end
	for _, id in ids do
		if data.cutscenes[id] then
			player:SetAttribute(`Cutscene_{id}`, true)
		end
	end
	player:SetAttribute("CutscenesReady", true) -- the client waits for this before it decides
end

return Cutscenes
