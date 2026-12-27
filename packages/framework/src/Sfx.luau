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
	"slideWhistle", -- rapid-Train juice: the streak's rising pitch (#888)
	"wurmRoar", -- the Mega-Wurm surfacing (#1164)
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

-- A channel's AudioFader gain (0..1) from the saved 0..100 setting; older saves default to
-- full volume. The Settings sliders write `settings.sfx`/`settings.music` (#1567).
function Sfx.volume(settings: any, channel: string): number
	local v = settings and settings[channel]
	return math.clamp((type(v) == "number" and v or 100) / 100, 0, 1)
end

-- Client player: one AudioPlayer per cue wired through the `SfxFader` bus to the device
-- output, so a single Volume write scales every cue (#1567). A looping AudioPlayer reads
-- the `sfx_music` attribute and rides `MusicFader`; a game without one stays silent until
-- its music asset lands, but the bus is live. `settings()` returns the current settings.
function Sfx.new(rbx: { Instance: any }, soundService: any, settings: () -> any)
	local out = rbx.Instance.new("AudioDeviceOutput")
	out.Parent = soundService
	local function bus(name: string): any
		local f = rbx.Instance.new("AudioFader")
		f.Name = name
		f.Parent = soundService
		local wire = rbx.Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance = f, out
		wire.Parent = f
		return f
	end
	local sfxBus, musicBus = bus("SfxFader"), bus("MusicFader")
	local music = rbx.Instance.new("AudioPlayer")
	music.Name, music.Looping, music.Parent = "MusicPlayer", true, soundService
	local musicWire = rbx.Instance.new("Wire")
	musicWire.SourceInstance, musicWire.TargetInstance = music, musicBus
	musicWire.Parent = music
	local players: { [string]: any } = {}
	local self = {}
	local function attr(name: string): any
		return soundService:GetAttribute(name)
	end
	function self.sync()
		local s = settings()
		soundService:SetAttribute("sfxMuted", not Sfx.enabled(s))
		sfxBus.Volume = Sfx.volume(s, "sfx")
		musicBus.Volume = Sfx.volume(s, "music")
		-- A game with music loops it; dropping the attribute stops it on the next sync.
		local id = Sfx.id(attr, "music")
		if id and music.Asset ~= id then
			music.Asset = id
			music:Play()
		elseif not id and (music.Asset or "") ~= "" then
			music.Asset = ""
			music:Stop()
		end
	end
	-- Whether this game has its own sound for a cue (so a built-in one can stand down).
	function self.has(cue: string): boolean
		return Sfx.id(attr, cue) ~= nil
	end
	function self.play(cue: string, speed: number?)
		if not Sfx.enabled(settings()) then
			return
		end
		local id = Sfx.id(attr, cue)
		if not id then
			return
		end
		local player = players[cue]
		if not player then
			player = rbx.Instance.new("AudioPlayer")
			player.Parent = soundService
			local wire = rbx.Instance.new("Wire")
			wire.SourceInstance, wire.TargetInstance = player, sfxBus
			wire.Parent = player
			players[cue] = player
		end
		if player.Asset ~= id then
			player.Asset = id
		end
		player.PlaybackSpeed = speed or 1
		player.TimePosition = 0
		player:Play()
	end
	self.sync()
	return self
end

return Sfx
