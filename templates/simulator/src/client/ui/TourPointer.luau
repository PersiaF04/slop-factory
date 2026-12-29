--!strict
-- TourPointer (#1213): the first-time tour's paper-cut hand. It points at the server's
-- highlighted step (the OnboardingStep attribute): Train, the Shop's upgrade and egg, a critter to
-- equip, the first zone, or the menu button that opens the card it lives in (shared/Tour.target).
-- A ring marks the control; a Skip chip rides under the hint line. Nothing blocks a tap: the hand
-- and ring never take input. Event driven (no per-frame work); the bob and pulse go through
-- Motion, so reduced motion and Effects: Lite hold them still. Client-only: the server runs it.
--
--   require(script.ui.TourPointer).mount(env, { hint = hint, cards = ..., targets = ..., ... })

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Onboarding = require(ReplicatedStorage.Framework.Onboarding)
local Tour = require(ReplicatedStorage.Simulator.Tour)
local MinigameSession = require(ReplicatedStorage.Simulator.MinigameSession)
local Motion = require(script.Parent.Motion)
local MinigameYield = require(script.Parent.MinigameYield)
local TourHand = require(script.Parent.TourHand)

local TourPointer = {}

TourPointer.BOB = 8 -- px the hand bobs toward its target
TourPointer.TIP = 0.45 -- the fingertip's distance from the hand's centre, in hand heights

export type Opts = {
	hint: GuiObject, -- the onboarding hint line; the Skip chip rides under it
	cards: { [string]: GuiObject }, -- shop, pets: Tour.target reads which are open
	targets: { [string]: () -> GuiObject? }, -- a Tour.target key -> that control now
	watch: { Instance }, -- lists whose rebuilt children move a target (the critter list)
	skip: () -> (), -- fires the SkipTour intent
}

-- The Shop tab a row was added to (ShopPanel's ShopTab attribute), if any.
local function tabOf(o: Instance?): string?
	while o and o:GetAttribute("ShopTab") == nil do
		o = o.Parent
	end
	return if o then o:GetAttribute("ShopTab") :: string? else nil
end

-- Drawn and attached: no hidden GuiObject on the way up to an enabled ScreenGui.
local function shown(o: Instance?): boolean
	while o and o:IsA("GuiObject") do
		if not o.Visible then
			return false
		end
		o = o.Parent
	end
	return o ~= nil and o:IsA("ScreenGui") and o.Enabled
end

-- Non-empty and intersecting the FX layer and every clipping ancestor (e.g. a ScrollingFrame).
local function onScreen(target: GuiObject, layer: GuiObject): boolean
	local pos, size = target.AbsolutePosition, target.AbsoluteSize
	local lp, ls = layer.AbsolutePosition, layer.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 or ls.X <= 0 or ls.Y <= 0 then
		return false
	end
	local x1, y1, x2, y2 = pos.X, pos.Y, pos.X + size.X, pos.Y + size.Y
	if x2 <= lp.X or y2 <= lp.Y or x1 >= lp.X + ls.X or y1 >= lp.Y + ls.Y then
		return false
	end
	local anc: Instance? = target.Parent
	while anc and anc:IsA("GuiObject") do
		if anc.ClipsDescendants then
			local ap, as = anc.AbsolutePosition, anc.AbsoluteSize
			if x2 <= ap.X or y2 <= ap.Y or x1 >= ap.X + as.X or y1 >= ap.Y + as.Y then
				return false
			end
		end
		anc = anc.Parent
	end
	return true
end

function TourPointer.mount(env: any, o: Opts)
	local motion, layer, player = env.motion, env.layers.get("FX"), Players.LocalPlayer
	local art = TourHand.build(layer, o.hint)
	local box, ring, chip = art.box, art.ring, art.chip
	motion.press(chip)
	chip.Activated:Connect(function()
		chip.Visible = false
		o.skip()
	end)

	-- Bob toward the target and pulse the ring, one chain per target; a new target ends it.
	local token, base, toward, watching = 0, UDim2.new(), 1, {} :: { RBXScriptConnection }
	local moving: Tween? = nil -- the running bob, cancelled when the target moves
	local function bob(mine: number, out: boolean)
		if mine ~= token or not motion.enabled() then
			return
		end
		local nudge = UDim2.fromOffset(0, if out then 0 else toward * TourPointer.BOB)
		moving = motion.tween(box, "rise", { Position = base + nudge }) -- device-check: ignore (follows a target)
		if not out then
			motion.scale(ring, "pulse")
		end
		task.delay(Motion.PRESET.rise.time, bob, mine, not out)
	end
	local inGame = false -- #1761: the hand and ring stay down while a session runs
	local function refresh()
		token += 1
		for _, c in watching do
			c:Disconnect()
		end
		table.clear(watching)
		-- #1862: read the attribute live, not only the watched flag — a signal that fired
		-- before mount or a stale flag can't leave the hand up mid-session.
		if inGame or Tour.paused(player, MinigameSession.ATTR) then
			box.Visible, ring.Visible, chip.Visible = false, false, false
			return
		end
		local step = player:GetAttribute(Onboarding.STEP) :: string?
		chip.Visible = step ~= nil
		local open = {}
		for name, card in o.cards do
			open[name] = card.Visible
		end
		local key = Tour.target(step, open)
		local get = key and o.targets[key]
		local found = get and get()
		local shop, tab = env.shop, found and tabOf(found)
		if shop and tab and shop.tab ~= tab and shop.tabs[tab] then
			found = shop.tabs[tab] -- a row on another Shop tab: point at that tab first
		end
		box.Visible = found ~= nil and shown(found) and shown(o.hint)
		ring.Visible = box.Visible
		if not found or not box.Visible then
			return
		end
		local target = found :: GuiObject
		local function place()
			if not onScreen(target, layer) or Tour.paused(player, MinigameSession.ATTR) then
				box.Visible, ring.Visible = false, false
				return
			end
			local at, size = target.AbsolutePosition - layer.AbsolutePosition, target.AbsoluteSize
			box.Visible, ring.Visible = true, true
			local p = Tour.place(
				{ x = at.X, y = at.Y, w = size.X, h = size.Y },
				layer.AbsoluteSize.Y,
				layer.AbsoluteSize.X,
				math.max(box.AbsoluteSize.X / 2, 24)
			)
			local reach = TourPointer.TIP * box.AbsoluteSize.Y * (if p.down then -1 else 1)
			box.Rotation, toward = if p.down then 180 else 0, if p.down then 1 else -1
			base = UDim2.fromOffset(p.x, p.y + reach)
			if moving then
				moving:Cancel() -- the next bob starts from the new place
			end
			box.Position = base
			local centre = UDim2.fromOffset(at.X + size.X / 2, at.Y + size.Y / 2)
			ring.Position = centre -- device-check: ignore (on the target, which its slot placed)
			ring.Size = UDim2.fromOffset(size.X + 12, size.Y + 12) -- device-check: ignore (the target's own px rect)
		end
		table.insert(watching, target:GetPropertyChangedSignal("AbsolutePosition"):Connect(place))
		table.insert(watching, target:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
		place()
		bob(token, false)
	end
	-- Many changes in one frame (a rebuilt list, a card swap) make one refresh.
	local queued = false
	local function soon()
		if not queued then
			queued = true
			task.defer(function()
				queued = false
				refresh()
			end)
		end
	end
	player:GetAttributeChangedSignal(Onboarding.STEP):Connect(soon)
	MinigameYield.watch(player, MinigameSession.ATTR, function(active)
		inGame = active
		soon()
	end)
	layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(soon)
	layer:GetPropertyChangedSignal("AbsolutePosition"):Connect(soon)
	o.hint:GetPropertyChangedSignal("Parent"):Connect(soon)
	o.hint:GetPropertyChangedSignal("Visible"):Connect(soon)
	for _, card in o.cards do
		card:GetPropertyChangedSignal("Visible"):Connect(soon)
	end
	for _, page in if env.shop then env.shop.pages else {} do -- a Shop tab switch
		page:GetPropertyChangedSignal("Visible"):Connect(soon)
	end
	for _, list in o.watch do
		list.ChildAdded:Connect(soon)
		list.ChildRemoved:Connect(soon)
	end
	soon()
end

return TourPointer
