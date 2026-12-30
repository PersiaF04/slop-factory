--!strict
-- Kite Rush's paper-cut icon set (#1194): original art drawn from Frames, no emoji and no image
-- assets. Each icon is a round medallion (`chit`, a Theme.base token) with paper shapes laid on
-- it in its Scale (0..1, centre anchored): `r` is Rotation in degrees, `round` a pill or oval,
-- `tone` the Theme.base token the shape is cut from. Pure, so a spec keeps every shape on its
-- coin; client/ui/IconArt turns one into Frames. Tones are token names, not colours, so an
-- event theme (Theme.event) recolours the whole set.
local Icons = {}

export type Piece = {
	x: number,
	y: number,
	w: number,
	h: number,
	r: number,
	tone: string,
	round: boolean?,
}
export type Art = { chit: string, pieces: { Piece } }

local function p(
	x: number,
	y: number,
	w: number,
	h: number,
	r: number,
	tone: string,
	round: boolean?
): Piece
	return table.freeze({ x = x, y = y, w = w, h = h, r = r, tone = tone, round = round })
end
local function art(chit: string, pieces: { Piece }, merge: boolean?): Art
	return table.freeze({ chit = chit, pieces = table.freeze(pieces), merge = merge })
end

Icons.ART = {
	heart = art("close", { -- a paper heart: the tilted body under its two lobes
		p(0.5, 0.58, 0.5, 0.5, 45, "paper", true),
		p(0.33, 0.4, 0.27, 0.27, 0, "paper", true),
		p(0.67, 0.4, 0.27, 0.27, 0, "paper", true),
	}),
	breeze = art("sky", { -- three wind streaks and a leaf riding them
		p(0.44, 0.33, 0.46, 0.1, 0, "paper", true),
		p(0.54, 0.5, 0.6, 0.1, 0, "paper", true),
		p(0.42, 0.67, 0.4, 0.1, 0, "paper", true),
		p(0.71, 0.68, 0.22, 0.12, -35, "buy", true),
		p(0.71, 0.68, 0.16, 0.03, -35, "ink"),
	}),
	gems = art("skyDeep", { -- a cut gem: crown band, faceted body, a glint
		p(0.5, 0.56, 0.38, 0.38, 45, "sky"),
		p(0.5, 0.4, 0.5, 0.12, 0, "sky"),
		p(0.5, 0.47, 0.5, 0.04, 0, "ink"),
		p(0.5, 0.6, 0.12, 0.12, 45, "chalk"),
	}),
	static = art("premium", { -- a zigzag bolt
		p(0.51, 0.32, 0.14, 0.42, 31, "ink"),
		p(0.5, 0.5, 0.3, 0.12, 0, "ink"),
		p(0.49, 0.68, 0.14, 0.42, 31, "ink"),
	}),
	shards = art("sky", { -- a crystal cluster with a glint on the tallest
		p(0.5, 0.48, 0.16, 0.56, 6, "skyDeep"),
		p(0.32, 0.6, 0.12, 0.34, -20, "skyDeep"),
		p(0.68, 0.62, 0.12, 0.3, 22, "skyDeep"),
		p(0.47, 0.38, 0.04, 0.2, 6, "chalk"),
	}),
	spice = art("paper", { -- a chilli with its green cap and stem
		p(0.47, 0.57, 0.24, 0.52, 32, "close", true),
		p(0.6, 0.35, 0.2, 0.09, 32, "buy", true),
		p(0.64, 0.26, 0.06, 0.14, 20, "buy"),
		p(0.44, 0.54, 0.05, 0.22, 32, "chalk", true),
	}),
	coin = art("premium", { -- any other currency: a stamped paper coin
		p(0.5, 0.5, 0.56, 0.56, 0, "paper", true),
		p(0.5, 0.5, 0.36, 0.36, 0, "kraft", true),
		p(0.5, 0.5, 0.08, 0.24, 0, "paper"),
	}),
	-- Menu buttons: one per HUD control, keyed as Icons.MENU names them.
	shop = art("buy", { -- a paper shopping bag with a folded lip and rope handles
		p(0.5, 0.6, 0.5, 0.42, 0, "paper"),
		p(0.5, 0.43, 0.5, 0.07, 0, "kraft"),
		p(0.4, 0.33, 0.06, 0.18, 0, "ink"),
		p(0.6, 0.33, 0.06, 0.18, 0, "ink"),
		p(0.5, 0.25, 0.26, 0.06, 0, "ink", true),
	}),
	index = art("accent", { -- a critter's paw print
		p(0.5, 0.62, 0.36, 0.28, 0, "paper", true),
		p(0.3, 0.42, 0.13, 0.16, -20, "paper", true),
		p(0.43, 0.32, 0.13, 0.16, -6, "paper", true),
		p(0.57, 0.32, 0.13, 0.16, 6, "paper", true),
		p(0.7, 0.42, 0.13, 0.16, 20, "paper", true),
	}),
	spin = art("premium", { -- the prize wheel: rim, three spokes, hub and pointer
		p(0.5, 0.52, 0.62, 0.62, 0, "paper", true),
		p(0.5, 0.52, 0.56, 0.06, 0, "close"),
		p(0.5, 0.52, 0.56, 0.06, 60, "close"),
		p(0.5, 0.52, 0.56, 0.06, -60, "close"),
		p(0.5, 0.52, 0.14, 0.14, 0, "ink", true),
		p(0.5, 0.2, 0.1, 0.1, 45, "ink"),
	}),
	settings = art("skyDeep", { -- a gear: four teeth bars, the wheel, its axle hole
		p(0.5, 0.5, 0.64, 0.14, 0, "paper"),
		p(0.5, 0.5, 0.64, 0.14, 45, "paper"),
		p(0.5, 0.5, 0.64, 0.14, 90, "paper"),
		p(0.5, 0.5, 0.64, 0.14, -45, "paper"),
		p(0.5, 0.5, 0.46, 0.46, 0, "paper", true),
		p(0.5, 0.5, 0.18, 0.18, 0, "ink", true),
	}),
	codes = art("accent", { -- a torn ticket with its perforation and a printed code
		p(0.5, 0.5, 0.62, 0.38, -12, "paper"),
		p(0.37, 0.53, 0.03, 0.32, -12, "kraft"),
		p(0.6, 0.45, 0.22, 0.06, -12, "ink"),
		p(0.6, 0.57, 0.16, 0.06, -12, "ink"),
	}),
	-- The Defence towers' critter icons (#1893): the tray's cards key them by species id.
	gale_moth = art("sky", { -- the moth: a slim body under two swept wings
		p(0.5, 0.56, 0.12, 0.52, 0, "paper", true),
		p(0.29, 0.42, 0.36, 0.3, -25, "paper", true),
		p(0.71, 0.42, 0.36, 0.3, 25, "paper", true),
	}),
	thunder_ray = art("skyDeep", { -- the ray: a wide diamond body, a wing-fin and its thin tail
		p(0.48, 0.46, 0.58, 0.4, 45, "paper", true),
		p(0.3, 0.5, 0.22, 0.1, -25, "paper", true),
		p(0.64, 0.73, 0.06, 0.34, -40, "paper", true),
	}),
	puff_sprite = art("accent", { -- the sprite: a round puff with two drift wisps
		p(0.5, 0.55, 0.5, 0.5, 0, "paper", true),
		p(0.3, 0.32, 0.2, 0.14, -15, "paper", true),
		p(0.66, 0.28, 0.24, 0.14, 10, "paper", true),
	}),
	leaf_glider = art("buy", { -- the glider: a swept leaf and its vein
		p(0.48, 0.5, 0.62, 0.4, -20, "paper", true),
		p(0.48, 0.5, 0.44, 0.05, -20, "ink"),
		p(0.68, 0.3, 0.14, 0.05, -20, "ink"),
	}),
	perks = art("premium", { -- a prize rosette and its two tails
		p(0.42, 0.74, 0.1, 0.26, 15, "close"),
		p(0.58, 0.74, 0.1, 0.26, -15, "close"),
		p(0.5, 0.42, 0.44, 0.44, 0, "close", true),
		p(0.5, 0.42, 0.24, 0.24, 0, "paper", true),
	}),
	rebirth = art("sky", { -- a sun rising over a green hill
		p(0.5, 0.58, 0.44, 0.44, 0, "premium", true),
		p(0.5, 0.22, 0.06, 0.14, 0, "premium"),
		p(0.26, 0.36, 0.06, 0.14, -50, "premium"),
		p(0.74, 0.36, 0.06, 0.14, 50, "premium"),
		p(0.5, 0.76, 0.72, 0.2, 0, "buy", true),
	}),
	train = art("accent", { -- a twister: stacked gusts narrowing to a point
		p(0.5, 0.26, 0.58, 0.1, 0, "paper", true),
		p(0.53, 0.4, 0.44, 0.1, 0, "paper", true),
		p(0.47, 0.54, 0.32, 0.1, 0, "paper", true),
		p(0.52, 0.67, 0.2, 0.1, 0, "paper", true),
		p(0.5, 0.78, 0.08, 0.08, 0, "paper", true),
	}),
	jump = art("buy", { -- an up arrow springing off the ground line (#1199)
		table.freeze({ x = 0.5, y = 0.33, w = 0.68, h = 0.34, r = 0, tone = "paper", head = true }), -- a smooth flat-based head
		p(0.5, 0.62, 0.26, 0.38, 0, "paper"), -- the shaft runs up into the head: no gap
	}, true),
	glide = art("accent", { -- an open kite riding two wind streaks (#1199)
		p(0.5, 0.4, 0.38, 0.38, 45, "paper"),
		p(0.5, 0.4, 0.5, 0.04, 0, "ink"),
		p(0.38, 0.72, 0.3, 0.07, 0, "sky", true),
		p(0.6, 0.78, 0.24, 0.07, 0, "sky", true),
	}),
	quests = art("skyDeep", { -- a wrapped gift with a gold bow
		p(0.5, 0.62, 0.5, 0.38, 0, "paper"),
		p(0.5, 0.42, 0.58, 0.12, 0, "paper"),
		p(0.5, 0.57, 0.1, 0.5, 0, "close"),
		p(0.41, 0.3, 0.16, 0.11, 25, "premium", true),
		p(0.59, 0.3, 0.16, 0.11, -25, "premium", true),
	}),
	journey = art("sky", { -- a kite with its spars and a bowed tail
		p(0.5, 0.42, 0.36, 0.36, 45, "accent"),
		p(0.5, 0.42, 0.04, 0.5, 0, "ink"),
		p(0.5, 0.42, 0.5, 0.04, 0, "ink"),
		p(0.5, 0.78, 0.04, 0.2, 0, "ink"),
		p(0.46, 0.76, 0.09, 0.05, 30, "close"),
	}),
	session = art("buy", { -- a target: today's session goals
		p(0.5, 0.5, 0.66, 0.66, 0, "paper", true),
		p(0.5, 0.5, 0.44, 0.44, 0, "close", true),
		p(0.5, 0.5, 0.22, 0.22, 0, "paper", true),
		p(0.5, 0.5, 0.08, 0.08, 0, "ink", true),
	}),
	back = art("skyDeep", { -- an arrow home
		p(0.56, 0.5, 0.42, 0.12, 0, "paper", true),
		p(0.39, 0.41, 0.28, 0.12, -45, "paper", true),
		p(0.39, 0.59, 0.28, 0.12, 45, "paper", true),
	}),
	clock = art("skyDeep", { -- a paper clock face: the AFK island's session timer (#1190)
		p(0.5, 0.5, 0.68, 0.68, 0, "paper", true),
		p(0.5, 0.4, 0.07, 0.24, 0, "ink", true),
		p(0.58, 0.55, 0.2, 0.07, 30, "ink", true),
		p(0.5, 0.5, 0.11, 0.11, 0, "accent", true),
	}),
	-- The friends boost chip (#1212): its medallion, the party pennant and the invite button.
	friends = art("skyDeep", { -- two paper friends, one stepping in front of the other
		p(0.62, 0.36, 0.2, 0.2, 0, "paper", true),
		p(0.62, 0.62, 0.3, 0.26, 0, "paper", true),
		p(0.4, 0.42, 0.22, 0.22, 0, "premium", true),
		p(0.4, 0.68, 0.34, 0.28, 0, "premium", true),
	}),
	-- Critter Defence's drones (#1813): the build-break preview's mini icons, one per
	-- Defence.ENEMIES typeId — the clockwork march drawn at coin size.
	drone_scout = art("paper", { -- the grey scout ball and its antenna tip
		p(0.5, 0.54, 0.34, 0.34, 0, "skyDeep", true),
		p(0.5, 0.3, 0.05, 0.12, 0, "ink"),
		p(0.5, 0.22, 0.09, 0.09, 0, "accent", true),
	}),
	drone_runner = art("paper", { -- the runner's dart and its speed trail
		p(0.42, 0.52, 0.34, 0.18, 0, "buy", true),
		p(0.62, 0.52, 0.16, 0.16, 45, "buy"),
		p(0.24, 0.52, 0.1, 0.06, 0, "ink", true),
	}),
	drone_plated = art("paper", { -- the armoured block, its plate line and rivets
		p(0.5, 0.5, 0.36, 0.36, 0, "ink"),
		p(0.5, 0.5, 0.4, 0.05, 0, "chalk"),
		p(0.37, 0.37, 0.07, 0.07, 0, "chalk", true),
		p(0.63, 0.63, 0.07, 0.07, 0, "chalk", true),
	}),
	drone_glider = art("paper", { -- the glider's swept wings, body and tail
		p(0.32, 0.46, 0.24, 0.1, -28, "sky"),
		p(0.68, 0.46, 0.24, 0.1, 28, "sky"),
		p(0.5, 0.5, 0.13, 0.13, 0, "ink", true),
		p(0.5, 0.62, 0.05, 0.12, 0, "ink"),
	}),
	drone_mite = art("paper", { -- the little mite and its splayed legs
		p(0.5, 0.48, 0.2, 0.2, 0, "accent", true),
		p(0.36, 0.6, 0.12, 0.04, 24, "ink"),
		p(0.64, 0.6, 0.12, 0.04, -24, "ink"),
		p(0.5, 0.66, 0.1, 0.04, 0, "ink"),
	}),
	drone_aegis = art("paper", { -- the aegis shield disc, its core and stud
		p(0.5, 0.5, 0.36, 0.36, 0, "sky", true),
		p(0.5, 0.5, 0.2, 0.2, 0, "skyDeep", true),
		p(0.5, 0.5, 0.08, 0.08, 0, "ink", true),
	}),
	drone_medic = art("paper", { -- the medic's shell and its chalk cross
		p(0.5, 0.52, 0.32, 0.32, 0, "buy", true),
		p(0.5, 0.52, 0.2, 0.06, 0, "chalk"),
		p(0.5, 0.52, 0.06, 0.2, 0, "chalk"),
	}),
	drone_walker = art("paper", { -- the Sovereign walker: tall body, accent crown, striding legs
		p(0.5, 0.5, 0.17, 0.34, 0, "ink"),
		p(0.5, 0.3, 0.16, 0.07, 0, "accent"),
		p(0.37, 0.66, 0.07, 0.14, 12, "ink"),
		p(0.63, 0.66, 0.07, 0.14, -12, "ink"),
	}),
	party = art("accent", { -- a pennant on its pole with a gold knob
		p(0.36, 0.52, 0.06, 0.56, 0, "ink"),
		p(0.55, 0.4, 0.34, 0.24, 0, "paper"),
		p(0.55, 0.4, 0.34, 0.06, 0, "buy"),
		p(0.36, 0.25, 0.1, 0.1, 0, "premium", true),
	}),
	invite = art("buy", { -- a sealed envelope and a gold plus
		p(0.5, 0.56, 0.6, 0.4, 0, "paper"),
		p(0.38, 0.45, 0.34, 0.05, 30, "kraft"),
		p(0.62, 0.45, 0.34, 0.05, -30, "kraft"),
		p(0.5, 0.54, 0.14, 0.14, 0, "close", true),
		p(0.72, 0.3, 0.18, 0.06, 0, "premium"),
		p(0.72, 0.3, 0.06, 0.18, 0, "premium"),
	}),
	group = art("premium", { -- a club banner on its rod, swallowtailed, with a kite crest
		p(0.5, 0.24, 0.62, 0.06, 0, "ink"),
		p(0.5, 0.52, 0.44, 0.48, 0, "skyDeep"),
		p(0.39, 0.76, 0.16, 0.16, 45, "skyDeep"),
		p(0.61, 0.76, 0.16, 0.16, 45, "skyDeep"),
		p(0.5, 0.48, 0.2, 0.2, 45, "accent"),
		p(0.5, 0.48, 0.03, 0.26, 0, "paper"),
	}),
	-- The Go reply toast's reasons (#1759): a padlock for `locked`, a mallet for `nopad`.
	padlock = art("skyDeep", { -- a paper padlock: squared shackle over a paper body
		p(0.36, 0.32, 0.09, 0.3, 0, "ink", true),
		p(0.64, 0.32, 0.09, 0.3, 0, "ink", true),
		p(0.5, 0.21, 0.36, 0.1, 0, "ink", true),
		p(0.5, 0.62, 0.52, 0.44, 0, "paper", true),
		p(0.5, 0.58, 0.12, 0.12, 0, "accent", true),
		p(0.5, 0.71, 0.05, 0.12, 0, "accent", true),
	}),
	hammer = art("buy", { -- a paper mallet: an ink head on a tilted handle
		p(0.42, 0.6, 0.1, 0.56, 45, "premium", true),
		p(0.64, 0.32, 0.48, 0.28, 45, "ink", true),
		p(0.64, 0.32, 0.38, 0.18, 45, "paper", true),
	}),
	-- The Sovereign Raid's phase icons (#1756 A3): one per RaidPhases.ORDER, worn by the
	-- MVP rows on the end card.
	raid_shields = art("close", { -- a paper shield: body, rim, centre rib, a glint
		p(0.5, 0.56, 0.42, 0.42, 0, "paper", true),
		p(0.5, 0.3, 0.48, 0.12, 0, "paper"),
		p(0.5, 0.52, 0.07, 0.42, 0, "ink"),
		p(0.39, 0.42, 0.05, 0.14, -15, "chalk"),
	}),
	raid_gears = art("accent", { -- a paper cog: a disc and hub ringed by six teeth
		p(0.5, 0.5, 0.4, 0.4, 0, "paper", true),
		p(0.5, 0.5, 0.14, 0.14, 0, "ink", true),
		p(0.5, 0.28, 0.12, 0.14, 0, "paper"),
		p(0.5, 0.72, 0.12, 0.14, 0, "paper"),
		p(0.28, 0.5, 0.14, 0.12, 0, "paper"),
		p(0.72, 0.5, 0.14, 0.12, 0, "paper"),
		p(0.34, 0.34, 0.11, 0.11, 0, "paper"),
		p(0.66, 0.66, 0.11, 0.11, 0, "paper"),
	}),
	raid_core = art("premium", { -- the core: an orb, its heart, a tilted orbit band
		p(0.5, 0.5, 0.42, 0.42, 0, "paper", true),
		p(0.5, 0.5, 0.22, 0.22, 0, "accent", true),
		p(0.5, 0.5, 0.56, 0.1, -25, "ink", true),
		p(0.41, 0.39, 0.05, 0.12, -20, "chalk"),
	}),
	-- Event reward medallions (#1164): the Dune quest cards draw the prize, never an emoji.
	spice_bag = art("premium", { -- a tied paper sack of spice with a sealed fold
		p(0.5, 0.58, 0.42, 0.38, 0, "paper"),
		p(0.5, 0.39, 0.46, 0.1, 0, "kraft"),
		p(0.5, 0.3, 0.18, 0.12, 0, "close", true),
	}),
	egg = art("sky", { -- a speckled paper egg
		p(0.5, 0.54, 0.38, 0.52, 0, "paper", true),
		p(0.42, 0.45, 0.07, 0.07, 0, "accent", true),
		p(0.58, 0.62, 0.06, 0.06, 0, "premium", true),
	}),
	mask = art("accent", { -- the desert mask hat: wide mask with two eye cuts
		p(0.5, 0.52, 0.58, 0.28, 0, "paper", true),
		p(0.36, 0.5, 0.1, 0.07, 0, "ink", true),
		p(0.64, 0.5, 0.1, 0.07, 0, "ink", true),
	}),
	badge = art("skyDeep", { -- a title rosette: two ribbon tails and a struck medallion
		p(0.42, 0.72, 0.1, 0.24, 15, "close"),
		p(0.58, 0.72, 0.1, 0.24, -15, "close"),
		p(0.5, 0.43, 0.44, 0.44, 0, "paper", true),
	}),
} :: { [string]: Art }

-- The icon for a Config currency name; one the set doesn't draw is the stamped coin.
function Icons.currency(name: string): Art
	return Icons.ART[string.lower(name)] or Icons.ART.coin
end

-- The medallion for an event quest reward table. The rarest/most specific prize wins when
-- a step pays several at once; an ordinary currency falls back to that currency's medallion.
function Icons.reward(reward: any): Art
	local name = if reward.hat
		then "mask"
		elseif reward.hatch then "egg"
		elseif reward.title then "badge"
		elseif reward.income or reward.boost then "breeze"
		elseif reward.currency == "Spice" then "spice_bag"
		else string.lower(reward.currency or "")
	return Icons.ART[name] or Icons.ART.coin
end

-- Every HUD control the set draws, by the menu name callers pass to Icons.menu.
Icons.MENU = table.freeze({
	"shop",
	"index",
	"spin",
	"settings",
	"codes",
	"perks",
	"rebirth",
	"train",
	"quests",
	"journey",
	"session",
	"back",
})

-- The icon for a menu button (Icons.MENU); an unknown name is a programming error.
function Icons.menu(name: string): Art
	return assert(Icons.ART[name], `Icons: no menu icon {name}`)
end

-- The icon for a drone typeId (Defence.ENEMIES); an unknown type falls back to the coin.
function Icons.drone(typeId: string): Art
	return Icons.ART["drone_" .. typeId] or Icons.ART.coin
end

-- A Defence tower's critter icon, keyed by its species id; the paw is the fallback.
function Icons.tower(speciesId: string): Art
	return Icons.ART[speciesId] or Icons.ART.index
end

-- The medallion for a raid phase (RaidPhases.ORDER), worn by the end card's MVP rows.
function Icons.raid(phase: string): Art
	return assert(Icons.ART["raid_" .. phase], `Icons: no raid icon {phase}`)
end

-- How far a rotated shape reaches from its centre, in medallion Scale (x, y).
function Icons.extent(piece: Piece): (number, number)
	local a = math.rad(piece.r)
	local c, s = math.abs(math.cos(a)), math.abs(math.sin(a))
	return (piece.w * c + piece.h * s) / 2, (piece.w * s + piece.h * c) / 2
end

table.freeze(Icons.ART)
return table.freeze(Icons)
