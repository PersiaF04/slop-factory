--!strict
-- Kite views (#1170): kites block the view less. Every frame the client fades any kite, yours or
-- another player's, that sits between the camera and your character or crowds the camera, and the
-- Settings card picks how kites draw: other players' and yours Show / Faded / Hide
-- (Accessibility's otherKites and myKite). Critters on a kite's line follow their flyer's kite;
-- a critter itself fades only when it is on the sight line or right at the lens (`petNear`).
-- Pure numbers: client/KiteFade draws them locally; the server never changes anyone's kite.

local KiteView = {}

KiteView.OTHERS = table.freeze({ "show", "faded", "hide" })
KiteView.MINE = table.freeze({ "show", "faded", "hide" }) -- Hide: equipped, just not drawn

KiteView.TUNING = table.freeze({
	fade = 0.75, -- a faded kite's transparency
	rate = 4, -- transparency a second while easing in or out (reduced motion: instant)
	margin = 1.5, -- studs of clearance around a kite before it counts as in the way
	near = 22, -- studs: a kite in front of the camera this close crowds the view
	petNear = 6, -- studs: a critter this close in front of the lens crowds it (they fly near you)
})

KiteView.STRINGS = table.freeze({
	otherKites = "Other kites",
	myKite = "My kite",
	critters = "Critters",
	show = "Show",
	faded = "Faded",
	hide = "Hide",
})

local function modes(mine: boolean): { string }
	return if mine then KiteView.MINE else KiteView.OTHERS
end

-- The saved mode, or "show" for anything else (an older save, a bad value).
function KiteView.mode(saved: any, mine: boolean): string
	return if table.find(modes(mine), saved) then saved else "show"
end

-- The value a tap sends next.
function KiteView.next(saved: any, mine: boolean): string
	local list = modes(mine)
	local i = table.find(list, KiteView.mode(saved, mine)) :: number
	return list[i % #list + 1]
end

-- "Other kites: Hide" / "My kite: Faded".
function KiteView.label(saved: any, mine: boolean, strings: typeof(KiteView.STRINGS)?): string
	local s: any = strings or KiteView.STRINGS
	return `{if mine then s.myKite else s.otherKites}: {s[KiteView.mode(saved, mine)]}`
end

-- "Critters: Faded": the Settings row for every critter (its modes are the other kites').
function KiteView.critterLabel(saved: any, strings: typeof(KiteView.STRINGS)?): string
	local s: any = strings or KiteView.STRINGS
	return `{s.critters}: {s[KiteView.mode(saved, false)]}`
end

type Vec = { X: number, Y: number, Z: number }

local function sub(a: Vec, b: Vec): (number, number, number)
	return a.X - b.X, a.Y - b.Y, a.Z - b.Z
end

-- Whether a kite of `radius` studs at `kite` is in the way: within its radius (plus margin) of
-- the sight line from the camera `eye` to your character `subject`, between the two; or in front
-- of the camera (`look`, a unit vector) and within `near` studs of it (TUNING.near unless
-- given), crowding the screen.
function KiteView.blocks(
	eye: Vec,
	look: Vec,
	subject: Vec,
	kite: Vec,
	radius: number,
	near: number?
): boolean
	local t = KiteView.TUNING
	local reach = radius + t.margin
	local dx, dy, dz = sub(kite, eye)
	local ahead = dx * look.X + dy * look.Y + dz * look.Z
	if ahead > 0 and dx * dx + dy * dy + dz * dz < ((near or t.near) + reach) ^ 2 then
		return true
	end
	local sx, sy, sz = sub(subject, eye)
	local long = sx * sx + sy * sy + sz * sz
	if long < 1e-6 then
		return false
	end
	local along = (dx * sx + dy * sy + dz * sz) / long -- 0 at the camera .. 1 at you
	if along <= 0 or along >= 1 then
		return false
	end
	local ox, oy, oz = dx - sx * along, dy - sy * along, dz - sz * along
	return ox * ox + oy * oy + oz * oz < reach * reach
end

-- The transparency a kite heads for: its mode's floor (Show 0, Faded `fade`, Hide 1), and at
-- least `fade` while it is in the way.
function KiteView.goal(mode: string, blocking: boolean): number
	local fade = KiteView.TUNING.fade
	local floor = if mode == "hide" then 1 elseif mode == "faded" then fade else 0
	return math.max(floor, if blocking then fade else 0)
end

-- One frame's step from `current` toward `goal`; `instant` (reduced motion) swaps at once.
function KiteView.step(current: number, goal: number, dt: number, instant: boolean): number
	if instant then
		return goal
	end
	local move = KiteView.TUNING.rate * math.max(dt, 0)
	return if current < goal then math.min(current + move, goal) else math.max(current - move, goal)
end

return table.freeze(KiteView)
