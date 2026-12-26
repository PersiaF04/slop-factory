--!strict
-- Short sound cues (button pop, purchase, level up, unlock, rebirth, hatch) on the Audio API.
-- A game supplies its audio as SoundService attributes `sfx_<cue>` (an asset id number or an
-- rbxassetid string; its map sets them), so templates play cues without hard-coding any
-- game's sounds, and a cue with no id stays silent. The player's soundEffects setting mutes
-- every cue; `muted` is mirrored to SoundService so a map's own scripts can respect it too.

local Sfx = {}

Sfx.CUES = {
	"click",
	"buy",
	"levelUp",
	"zoneUnlock",
	"newKite",
	"rebirth",
	"hatch",
	"needMore",
	"rushTap",
}

-- The asset a cue plays, from an attribute reader (`attr(name)`); nil when the game has none.
function Sfx.id(attr: (string) -> any, cue: string): string?
	local value = attr(`sfx_{cue}`)
	if type(value) == "number" and value > 0 then
		return `rbxassetid://{math.floor(value)}`
	elseif type(value) == "string" and value ~= "" then
		return value
	end
	return nil
end

-- Whether cues should sound for these settings (older saves without the key play sound).
function Sfx.enabled(settings: any): boolean
	return not (settings and settings.soundEffects == false)
end

-- Client player: one AudioPlayer per cue, wired to the device output. `settings()` returns
-- the player's current settings.
function Sfx.new(rbx: { Instance: any }, soundService: any, settings: () -> any)
	local out = rbx.Instance.new("AudioDeviceOutput")
	out.Parent = soundService
	local players: { [string]: any } = {}
	local self = {}
	function self.sync()
		soundService:SetAttribute("sfxMuted", not Sfx.enabled(settings()))
	end
	-- Whether this game has its own sound for a cue (so a built-in one can stand down).
	function self.has(cue: string): boolean
		return Sfx.id(function(name)
			return soundService:GetAttribute(name)
		end, cue) ~= nil
	end
	function self.play(cue: string)
		if not Sfx.enabled(settings()) then
			return
		end
		local id = Sfx.id(function(name)
			return soundService:GetAttribute(name)
		end, cue)
		if not id then
			return
		end
		local player = players[cue]
		if not player then
			player = rbx.Instance.new("AudioPlayer")
			player.Parent = soundService
			local wire = rbx.Instance.new("Wire")
			wire.SourceInstance, wire.TargetInstance = player, out
			wire.Parent = player
			players[cue] = player
		end
		if player.Asset ~= id then
			player.Asset = id
		end
		player.TimePosition = 0
		player:Play()
	end
	self.sync()
	return self
end

return Sfx
