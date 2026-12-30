--!strict
-- Player accessibility settings, saved with the player's data (data.settings) so they follow
-- them to every server: text size, reduced motion, camera shake, sound effects, goal hints and
-- the effects level (auto / full / lite, #1146), colour-blind rarity cues (#1196) and how kites
-- draw locally (#1170: others' kites show / faded / hide, yours show / faded). The server
-- validates and stores them; clients read them to scale text, tone down motion and fade kites.

export type Settings = {
	textScale: number,
	reducedMotion: boolean,
	cameraShake: boolean,
	soundEffects: boolean,
	goalHints: boolean, -- the next-goal rail and first-minute hint lines
	effects: string, -- one of EFFECTS; "auto" lets the client pick from the device (#1146)
	rarityCues: boolean, -- a pattern and an icon per rarity, never its colour alone (#1196)
	otherKites: string, -- one of OTHER_KITES: other players' kites, drawn locally only (#1170)
	myKite: string, -- one of MY_KITE: your own kite (#1170)
	critters: string, -- one of CRITTERS: every critter, drawn locally only (Persia, 12-27)
	music: number, -- music channel volume 0..100 (#1567)
	sfx: number, -- sound-effect volume 0..100 (#1567)
	invertY: boolean, -- invert up/down steering (#1902 R12: the race's pitch)
}

local RateLimit = require("./RateLimit")
local Remote = require("./Remote")
local Validate = require("./Validate")

local Accessibility = {}

Accessibility.TEXT_SCALES = { 1, 1.25, 1.5 }
Accessibility.EFFECTS = { "auto", "full", "lite" }
Accessibility.OTHER_KITES = { "show", "faded", "hide" }
-- Hide too since 12-27 (Persia): your kite and critters stay equipped, perks and auras kept.
Accessibility.MY_KITE = { "show", "faded", "hide" }
Accessibility.CRITTERS = { "show", "faded", "hide" } -- still equipped and paying when hidden
Accessibility.VOLUMES = { "music", "sfx" } -- 0..100 sliders (#1567)
Accessibility.KEYS = {
	"textScale",
	"reducedMotion",
	"cameraShake",
	"soundEffects",
	"goalHints",
	"effects",
	"rarityCues",
	"otherKites",
	"myKite",
	"critters",
	"music",
	"sfx",
	"invertY",
}

-- Save-schema defaults: add `settings = Accessibility.defaults()` to a template's defaults.
function Accessibility.defaults(): Settings
	return {
		textScale = 1,
		reducedMotion = false,
		cameraShake = true,
		soundEffects = true,
		goalHints = false, -- off until a player asks for them: the bars sat over the character
		effects = "auto",
		rarityCues = false,
		otherKites = "show",
		myKite = "show",
		critters = "show",
		music = 80,
		sfx = 100, -- cues stay at today's mix until a player turns them down
		invertY = false,
	}
end

-- The server-side handler for a settings change. Unknown keys and bad values are refused,
-- so a client can never store anything but these settings.
function Accessibility.set(data: any, key: string, value: any): boolean
	local ok = if key == "textScale"
		then table.find(Accessibility.TEXT_SCALES, value) ~= nil
		elseif key == "effects" then table.find(Accessibility.EFFECTS, value) ~= nil
		elseif key == "otherKites" then table.find(Accessibility.OTHER_KITES, value) ~= nil
		elseif key == "myKite" then table.find(Accessibility.MY_KITE, value) ~= nil
		elseif key == "critters" then table.find(Accessibility.CRITTERS, value) ~= nil
		elseif table.find(Accessibility.VOLUMES, key) then type(value) == "number"
			and value % 1 == 0
			and value >= 0
			and value <= 100
		else table.find(Accessibility.KEYS, key) ~= nil and type(value) == "boolean"
	if ok then
		data.settings = data.settings or Accessibility.defaults()
		data.settings[key] = value
	end
	return ok
end

-- Saved settings over the defaults (older saves may lack some).
function Accessibility.get(data: any): Settings
	local settings = Accessibility.defaults()
	for _, key in Accessibility.KEYS do
		local saved = data.settings and data.settings[key]
		if saved ~= nil then
			(settings :: any)[key] = saved
		end
	end
	return settings
end

-- Camera shake to apply: none when shake is off or motion is reduced.
function Accessibility.shake(settings: Settings, amount: number): number
	return if settings.cameraShake and not settings.reducedMotion then amount else 0
end

-- Tween length to use: instant when motion is reduced.
function Accessibility.tween(settings: Settings, seconds: number): number
	return if settings.reducedMotion then 0 else seconds
end

-- Text size in points at the player's scale, never under the 14 pt readable minimum.
function Accessibility.textSize(settings: Settings, base: number): number
	return math.max(14, math.floor(base * settings.textScale + 0.5))
end

-- Server wiring: a guarded SetAccessibility(key, value) intent saves a setting, and
-- AccessibilitySync sends the player's settings back after each change and on `push`.
-- `event(name)` makes a RemoteEvent (a fake in specs); `saves` is the template's Saves.
-- `onSet(player, key, value)`, when given, runs after each accepted change (analytics, #1196).
-- `options.players` (specs inject it; the Players service in-game) frees the intent's rate
-- bucket when a player leaves; `options.limiter` overrides the bucket (specs).
function Accessibility.serve(
	saves: any,
	event: (name: string) -> any,
	onSet: ((player: any, key: string, value: any) -> ())?,
	options: { players: any?, limiter: RateLimit.RateLimit? }?
)
	local sync = event("AccessibilitySync")
	local function push(player: any)
		local data = saves.get(player)
		if data then
			sync:FireClient(player, Accessibility.get(data))
		end
	end
	local limiter = (options and options.limiter) or RateLimit.new(5, 1)
	event("SetAccessibility").OnServerEvent:Connect(Remote.guard({
		checks = {
			Validate.oneOf(Accessibility.KEYS),
			function(value: any)
				local kind = type(value) -- set() then checks the exact value per key
				return kind == "number" or kind == "boolean" or kind == "string" and #value <= 8
			end,
		},
		limiter = limiter,
		handler = function(player, key, value)
			local data = saves.get(player)
			if data and Accessibility.set(data, key, value) then
				push(player)
				if onSet then
					onSet(player, key, value)
				end
			end
		end,
	}))
	Remote.forgetOnLeave(limiter, options and options.players)
	return { push = push }
end

return Accessibility
