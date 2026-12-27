--!strict
-- ZoneRoute (#1205, part of #1175): the HUD's zone bar as a kite route (rules in shared/ZoneRoute).
-- The zone's emblem on the left, the next zone's veiled preview on the right, the kite string
-- (client/ui/RouteString) between them under the line. At 100% the preview's veil lifts with a
-- pop and the card breathes a gold glow until the server unlocks it; an unlock bumps the new
-- emblem in and restarts the kite. The card is one tap target that opens Journey. Emblems
-- rebuild only on a zone change; `step` rides the HUD's wind loop. Gated motion: no hover, pops
-- or breathing, and the glow holds steady.
local ZoneRouteView = {}

ZoneRouteView.VEIL = 0.45 -- the locked preview's ink cover
ZoneRouteView.HERE, ZoneRouteView.NEXT = 1.3, 1.05 -- emblem sizes, as shares of the card's height

export type Env = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/Enum
	motion: any, -- env.motion: tween, scale, spring, press, enabled
}

function ZoneRouteView.new(env: Env, o: { [string]: any })
	local rbx, motion, rules, Theme = env.rbx, env.motion, o.rules, o.theme
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
	local function new(class: string, parent: any, props: { [string]: any }): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local function at(f: any, x: number, y: number)
		f.AnchorPoint = Vector2.new(0.5, if y == 0 then 0 else 0.5)
		f.Position = UDim2.fromScale(x, y) -- device-check: ignore (a spot inside the slot-placed card)
	end

	local root = rbx.Instance.new("Frame")
	root.Name, root.BackgroundTransparency = "ZoneRoute", 1
	root.Size = UDim2.fromScale(1, 1) -- the slot-placed journey card's
	local glow = new("UIStroke", root, { Color = rbx.Color3.fromHex(Theme.base.premium) })
	glow.Thickness, glow.Transparency = Theme.stroke.bold, 1
	local route = o.route.new(env, { theme = Theme, rules = rules })
	route.root.Size = UDim2.fromScale(0.56, 0.3)
	at(route.root, 0.51, 0.76)
	route.root.Parent = root
	o.text.Size, o.text.ZIndex = UDim2.fromScale(0.56, 0.58), 3 -- the caller's line, its colours kept
	at(o.text, 0.51, 0)
	o.text.Parent = root

	local function emblem(id: string, x: number, size: number): any
		local look = { rbx = rbx, motion = motion, theme = Theme }
		look.tokens = o.zoneTheme.tokens(o.config, id) -- the zone's tinted sky on its coin
		local art = o.iconArt.new(look, rules.art(o.config, id))
		art.frame.Name, art.frame.ZIndex = if x == 0 then "Here" else "Next", 6
		art.frame.Size = UDim2.fromScale(size, size)
		art.frame.SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY
		at(art.frame, x, 0.5)
		art.frame.Parent = root
		return art
	end

	local view = { root = root }
	local here, there, hereId, nextId = nil :: any, nil :: any, nil :: string?, nil :: string?
	local veil, ready = nil :: any, false
	local spring = motion.spring(0, route.show, 1) -- critically damped: each tick pops once

	-- Show `state` (shared/ZoneRoute.state) and its `line` (ZoneRoute.label).
	function view.set(state: any, line: string)
		o.text.Text = line
		if state.here.id ~= hereId then
			local first = hereId == nil
			if here then
				here.frame:Destroy()
			end
			hereId, here = state.here.id, emblem(state.here.id, 0, ZoneRouteView.HERE)
			if not first then -- a zone unlocked: the new emblem bumps, the kite starts over
				here.bump()
				spring.snap(0)
			end
		end
		local id = state.next and state.next.id
		if id ~= nextId then
			if there then
				there.frame:Destroy()
			end
			nextId, there, veil, ready = id, id and emblem(id, 1, ZoneRouteView.NEXT), nil, false
			if there then -- the locked preview under an ink cover
				veil =
					new("Frame", there.frame, { Name = "Veil", BorderSizePixel = 0, ZIndex = 20 })
				veil.BackgroundColor3 = rbx.Color3.fromHex(Theme.base.ink)
				veil.BackgroundTransparency = ZoneRouteView.VEIL
				veil.Size = UDim2.fromScale(0.9, 0.9)
				at(veil, 0.5, 0.5)
				new("UICorner", veil, { CornerRadius = rbx.UDim.new(1, 0) })
			end
		end
		spring.set(rules.fill(state))
		if state.ready ~= ready and veil then -- the price is in hand (or spent elsewhere)
			local cover = if state.ready then 1 else ZoneRouteView.VEIL
			motion.tween(veil, "fade", { BackgroundTransparency = cover })
			if state.ready then
				there.bump()
			end
		end
		ready = state.ready
		view.step(0, 0) -- settle the kite and the glow; the wind loop takes over while live
	end

	-- Hover the kite and breathe the ready glow; the HUD's shared wind loop calls this while live.
	function view.step(clock: number, wind: number)
		route.hover(rules.bob(clock, wind))
		local live = motion.enabled() and clock > 0
		glow.Transparency = if not ready
			then 1
			elseif live then rules.glow(clock)
			else rules.GLOW.high
	end

	-- One tap target over the card, at least 44 px on short landscape phones: it opens Journey.
	local tap = new("TextButton", root, { Name = "Tap", Text = "", BackgroundTransparency = 1 })
	tap.Size, tap.ZIndex, tap.AutoButtonColor = UDim2.fromScale(1, 1), 30, false
	at(tap, 0.5, 0.5)
	new("UISizeConstraint", tap, { MinSize = Vector2.new(44, 44) })
	motion.press(tap, root)
	o.bind(tap, o.onTap) -- (button, fn): the caller connects Activated

	return view
end

return table.freeze(ZoneRouteView)
