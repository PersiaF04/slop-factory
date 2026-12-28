--!strict
-- The place-anywhere placement UI (#1893 L3): while a tower is armed the pointer's (or
-- thumb's) board point snaps to DefenceMaps' 4-stud grid, the injected `ghost` paints the
-- critter, its green/red tile and the range ring — grown by rangeBonus on a ledge — and a
-- why chip names the refusal. Confirm/cancel sit bottom-right, clear of the board's centre.
-- `place(uid, x, z)` is the DefencePlace remote's {uid, x, z} tuple on snapped studs;
-- `uid` comes in on render's v so the mount passes the tuple straight through.
local DefencePlace = {}

DefencePlace.TEXT = table.freeze({
	yes = "Build",
	no = "Cancel",
	edge = "Off the board",
	blocked = "Blocked ground",
	path = "On the path",
	tower = "Too close to a tower",
})

function DefencePlace.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end
	local host -- the bottom-right host the pills and why chip sit in
	local function pill(name: string, x: number, surface: string): any
		local b = new("TextButton", {
			Name = name,
			AutoButtonColor = false,
			Position = UDim2.fromScale(x, 0.62), -- device-check: ignore (a pill inside the host)
			Size = UDim2.fromScale(0.46, 0.34),
			BackgroundColor3 = hex(tokens[surface]),
			TextColor3 = hex(Theme.textOn(tokens, surface)),
			FontFace = Theme.font("label", rbx.Font, rbx.Enum),
			TextSize = Theme.size("label", d.phone),
		}, host)
		new("UICorner", { CornerRadius = rbx.UDim.new(0.5, 0) }, b)
		new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, b)
		new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, b)
		return b
	end
	host = new(
		"Frame",
		{ Name = "DefencePlace", BackgroundTransparency = 1, Visible = false },
		d.layer
	)
	d.Fit.apply(host, d.slot)
	local why = new("TextLabel", {
		Name = "Why",
		Position = UDim2.fromScale(0, 0.04), -- device-check: ignore (a chip inside the host)
		Size = UDim2.fromScale(1, 0.5),
		BackgroundColor3 = hex(tokens.paper),
		FontFace = Theme.font("label", rbx.Font, rbx.Enum),
		TextSize = Theme.size("label", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
		Visible = false,
	}, host)
	new("UICorner", { CornerRadius = rbx.UDim.new(0.4, 0) }, why)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, why)
	local yes, no = pill("Yes", 0.52, "buy"), pill("No", 0.02, "kraft")
	yes.Text, no.Text = DefencePlace.TEXT.yes, DefencePlace.TEXT.no

	local api = { root = host }
	local aim: any = nil -- the armed spot: { x, z, ok }
	function api.render(v: any) -- { aim = { x, z } | nil, map, towers, range } in board studs
		if v == nil or v.aim == nil then
			host.Visible, aim = false, nil
			if d.ghost then
				d.ghost(nil)
			end
			return
		end
		local maps = d.maps
		local x, z = maps.snap(v.aim.x), maps.snap(v.aim.z)
		local ok, whyNot = maps.canPlace(v.map, x, z, v.towers or {})
		local ring = (v.range or 0) * maps.rangeBonus(maps.heightAt(v.map, x, z))
		aim = { x = x, z = z, ok = ok, uid = v.uid }
		if d.ghost then
			d.ghost(x, z, ok, ring)
		end
		host.Visible = true
		why.Visible = not ok
		why.Text = DefencePlace.TEXT[whyNot or ""] or ""
		yes.TextTransparency = if ok then 0 else 0.35 -- dimmed ink while it can't build
	end
	d.bind(yes, function()
		if aim and aim.ok then
			d.place(aim.uid, aim.x, aim.z)
		end
	end)
	d.bind(no, function()
		if d.cancel then
			d.cancel()
		end
		api.render(nil)
	end)
	return api
end

return DefencePlace
