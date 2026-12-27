--!strict
-- Store emblems (#1184): the Robux store page's own cut-paper icons, in ShopArt's shape format
-- (#1176) so the Shop and the store speak one visual language and one builder draws both. No
-- images, no emoji: each is a disc of `back` holding a few ink-edged paper scraps. Zone Warp
-- reuses the Shop's warp swirl. A spec keeps every piece inside its square on a Theme colour.

local ShopArt = require("./ShopArt")

local function s(x, y, w, h, colour, rot, round): ShopArt.Shape
	return table.freeze({
		x = x,
		y = y,
		w = w,
		h = h,
		colour = colour,
		rot = rot,
		round = round,
		edge = true,
	})
end
local function icon(back: string, shapes: { ShopArt.Shape }): ShopArt.Icon
	return table.freeze({ back = back, shapes = table.freeze(shapes) })
end

local Emblems: { [string]: ShopArt.Icon } = {
	-- Three wind streaks and a curl: Breeze multipliers and 2x Breeze.
	breeze = icon("skyDeep", {
		s(0.46, 0.32, 0.56, 0.1, "chalk", 0),
		s(0.4, 0.5, 0.6, 0.1, "chalk", 0),
		s(0.54, 0.68, 0.5, 0.1, "chalk", 0),
		s(0.78, 0.3, 0.16, 0.16, "sky", 0, true),
	}),
	-- A four-leaf clover on a stem: luck.
	luck = icon("buy", {
		s(0.56, 0.72, 0.06, 0.3, "paper", -25),
		s(0.38, 0.38, 0.28, 0.28, "paper", 0, true),
		s(0.62, 0.38, 0.28, 0.28, "paper", 0, true),
		s(0.38, 0.6, 0.28, 0.28, "paper", 0, true),
		s(0.62, 0.6, 0.28, 0.28, "paper", 0, true),
	}),
	-- A paper crown with a ruby: VIP.
	vip = icon("skyDeep", {
		s(0.3, 0.46, 0.18, 0.18, "premium", 45),
		s(0.7, 0.46, 0.18, 0.18, "premium", 45),
		s(0.5, 0.38, 0.22, 0.22, "premium", 45),
		s(0.5, 0.64, 0.6, 0.16, "premium", 0),
		s(0.5, 0.64, 0.1, 0.1, "close", 0, true),
	}),
	-- A cog: things that run for you.
	auto = icon("accent", {
		s(0.5, 0.5, 0.7, 0.14, "chalk", 0),
		s(0.5, 0.5, 0.7, 0.14, "chalk", 45),
		s(0.5, 0.5, 0.7, 0.14, "chalk", 90),
		s(0.5, 0.5, 0.7, 0.14, "chalk", 135),
		s(0.5, 0.5, 0.46, 0.46, "chalk", 0, true),
		s(0.5, 0.5, 0.18, 0.18, "accent", 0, true),
	}),
	-- Three slots and a plus: more critter slots.
	slots = icon("skyDeep", {
		s(0.24, 0.56, 0.22, 0.22, "paper", 0),
		s(0.5, 0.56, 0.22, 0.22, "paper", 0),
		s(0.76, 0.56, 0.22, 0.22, "paper", 0),
		s(0.76, 0.24, 0.24, 0.07, "buy", 0),
		s(0.76, 0.24, 0.07, 0.24, "buy", 0),
	}),
	-- A cracking egg: faster, automatic and triple hatches.
	hatch = icon("skyDeep", {
		s(0.5, 0.54, 0.5, 0.64, "paper", 0, true),
		s(0.4, 0.5, 0.14, 0.05, "kraft", 30),
		s(0.5, 0.5, 0.14, 0.05, "kraft", -30),
		s(0.6, 0.5, 0.14, 0.05, "kraft", 30),
	}),
	-- An eight-point star: rebirths.
	rebirth = icon("skyDeep", {
		s(0.5, 0.5, 0.5, 0.5, "premium", 0),
		s(0.5, 0.5, 0.5, 0.5, "premium", 45),
		s(0.5, 0.5, 0.2, 0.2, "paper", 0, true),
	}),
	warp = ShopArt.ICON.warp,
	-- A lightning bolt on ink: Cosmic Static.
	static = icon("ink", {
		s(0.58, 0.32, 0.16, 0.4, "premium", 20),
		s(0.42, 0.68, 0.16, 0.4, "premium", 20),
		s(0.5, 0.5, 0.36, 0.1, "premium", -10),
	}),
	-- Rainbow ribbons beside a little kite: the trail cosmetic.
	trail = icon("ink", {
		s(0.42, 0.42, 0.6, 0.1, "close", -35),
		s(0.5, 0.52, 0.6, 0.1, "premium", -35),
		s(0.58, 0.62, 0.6, 0.1, "buy", -35),
		s(0.78, 0.24, 0.2, 0.2, "accent", 45),
	}),
	-- A cut gem with a shine: Gems.
	gems = icon("skyDeep", {
		s(0.5, 0.5, 0.5, 0.5, "sky", 45),
		s(0.42, 0.42, 0.14, 0.14, "chalk", 45),
	}),
	-- A strapped kraft crate: minutes of income in a box.
	crate = icon("ink", {
		s(0.5, 0.56, 0.62, 0.48, "kraft", 0),
		s(0.5, 0.56, 0.1, 0.48, "accent", 0),
		s(0.5, 0.32, 0.7, 0.12, "kraft", 0),
		s(0.5, 0.56, 0.16, 0.16, "chalk", 0, true),
	}),
	-- A prize wheel and its pointer: Extra Spin.
	spin = icon("accent", {
		s(0.5, 0.54, 0.66, 0.66, "paper", 0, true),
		s(0.5, 0.54, 0.62, 0.05, "accent", 0),
		s(0.5, 0.54, 0.62, 0.05, "accent", 60),
		s(0.5, 0.54, 0.62, 0.05, "accent", 120),
		s(0.5, 0.54, 0.16, 0.16, "premium", 0, true),
		s(0.5, 0.16, 0.14, 0.14, "close", 45),
	}),
	-- A paper heart: Raid Revive.
	revive = icon("close", {
		s(0.5, 0.56, 0.34, 0.34, "paper", 45),
		s(0.38, 0.42, 0.3, 0.3, "paper", 0, true),
		s(0.62, 0.42, 0.3, 0.3, "paper", 0, true),
	}),
	-- Fast-forward chevrons: Skip the Wait.
	skip = icon("skyDeep", {
		s(0.38, 0.41, 0.08, 0.3, "chalk", -45),
		s(0.38, 0.59, 0.08, 0.3, "chalk", 45),
		s(0.6, 0.41, 0.08, 0.3, "chalk", -45),
		s(0.6, 0.59, 0.08, 0.3, "chalk", 45),
	}),
}

return table.freeze(Emblems)
