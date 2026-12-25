--!strict
-- Sound kit (#295 part 23): one registry slot per game moment, each holding either an
-- original SFX we generated (its prompt kept as provenance) or a Creator Store asset id
-- (Roblox-published, or a public one that already passed Roblox moderation, its creator
-- named). The meme pack is owner-priority originals wired to comedy moments. Promo
-- exports only ever take originals — never Creator Store ids — and a monthly check can
-- flag removed ids so their slot falls back to the original. Volume and ducking
-- presets feed the SFX slider; the mute preset is zero everywhere.

local Sounds = {}

export type Source = "original" | "creator-store-roblox" | "creator-store-public"
export type Slot = { source: Source, assetId: string?, prompt: string?, creator: string? }
export type Registry = { [string]: Slot }

-- The moments every game gets a sound for.
Sounds.SLOTS = {
	"click",
	"coin",
	"upgrade",
	"levelUp",
	"achievement",
	"badge",
	"rareReveal",
	"transform",
	"streak",
	"eventStart",
	"funnyFail",
}

-- Meme-pack originals (owner priority): generated ourselves, prompt stored, never a
-- ripped recording — Roblox audio moderation strikes uploaded copyrighted audio.
Sounds.MEME = {
	"bassBoom",
	"bruh",
	"recordScratch",
	"dramaticSting",
	"sadTrombone",
	"airHorn",
	"crowdWow",
	"cartoonBonk",
	"errorBlip",
	"suspenseRiser",
}

-- UI-kit events (parts 17-21) and the slot each one fires.
Sounds.KIT_EVENTS = {
	click = "click",
	goalDone = "achievement",
	pop = "coin",
	counter = "coin",
	reveal = "rareReveal",
	toast = "crowdWow",
	pulse = "click",
	nudge = "click",
	join = "streak",
	away = "coin",
	banner = "eventStart",
	summary = "levelUp",
	funnyFail = "funnyFail",
} :: { [string]: string }

Sounds.VOLUME = { master = 1, ui = 0.8, world = 0.9, duck = 0.3 }

-- The volume a bus plays at; the SFX slider's zero is a true mute.
function Sounds.level(bus: string, slider: number): number
	local base = (Sounds.VOLUME :: any)[bus] or Sounds.VOLUME.master
	return base * math.clamp(slider, 0, 1)
end

-- The slot an event plays, or nil for a silent event.
function Sounds.eventSlot(event: string): string?
	return Sounds.KIT_EVENTS[event]
end

-- Errors on a registry: every SLOTS entry filled, ids and provenance present.
function Sounds.validate(registry: Registry): { string }
	local errors = {}
	for _, name in Sounds.SLOTS do
		local slot = registry[name]
		if slot == nil then
			table.insert(errors, `{name}: missing slot`)
		elseif slot.source == "original" then
			if type(slot.prompt) ~= "string" or slot.prompt == "" then
				table.insert(errors, `{name}: original needs its generation prompt`)
			end
		else
			if type(slot.assetId) ~= "string" or slot.assetId == "" then
				table.insert(errors, `{name}: creator store slot needs an assetId`)
			end
			if
				slot.source == "creator-store-public"
				and (type(slot.creator) ~= "string" or slot.creator == "")
			then
				table.insert(errors, `{name}: public creator store slot names its creator`)
			end
		end
	end
	return errors
end

-- What a promo export may use: originals only, never Creator Store ids.
function Sounds.forExport(registry: Registry): Registry
	local out = {}
	for name, slot in registry do
		if slot.source == "original" then
			out[name] = slot
		end
	end
	return out
end

-- Monthly check: creator store ids Roblox removed fall back to the slot's original.
function Sounds.flagRemoved(registry: Registry, removedIds: { [string]: boolean }): { string }
	local flagged = {}
	for name, slot in registry do
		if slot.source ~= "original" and slot.assetId and removedIds[slot.assetId] then
			table.insert(flagged, name)
		end
	end
	return flagged
end

return Sounds
