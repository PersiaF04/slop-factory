--!strict
-- ZoneRoute (#1205, part of #1175): the HUD's zone bar as a kite route (rules in shared/ZoneRoute).
-- The zone's emblem on the left, the next zone's veiled preview on the right, the kite string
-- (client/ui/RouteString) between them under the line. An unlock bumps the new emblem in and
-- restarts the kite. Emblems rebuild only on a zone change; `step` rides the HUD's wind loop.
-- Gated motion: no hover or pops.
local ZoneRouteView = {}

ZoneRouteView.HERE, ZoneRouteView.NEXT = 1.3, 1.05 -- emblem sizes, as shares of the card's height

export type Env = {
	rbx: any, -- Instance/UDim2/Vector2/Enum
	motion: any, -- env.motion: tween, scale, spring, enabled
}

function ZoneRouteView.new(env: Env, o: { [string]: any })
	local rbx, motion, rules, Theme = env.rbx, env.motion, o.rules, o.theme
	local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
	local function at(f: any, x: number, y: number)
		f.AnchorPoint = Vector2.new(0.5, if y == 0 then 0 else 0.5)
		f.Position = UDim2.fromScale(x, y) -- device-check: ignore (a spot inside the slot-placed card)
	end

	local root = rbx.Instance.new("Frame")
	root.Name, root.BackgroundTransparency = "ZoneRoute", 1
	root.Size = UDim2.fromScale(1, 1) -- the slot-placed journey card's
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
			nextId, there = id, id and emblem(id, 1, ZoneRouteView.NEXT)
		end
		spring.set(rules.fill(state))
		view.step(0, 0) -- settle the kite; the wind loop takes over while live
	end

	-- Hover the kite; the HUD's shared wind loop calls this while live.
	function view.step(clock: number, wind: number)
		route.hover(rules.bob(clock, wind))
	end

	return view
end

return table.freeze(ZoneRouteView)
