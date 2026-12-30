--!strict
-- ZoneHud (#1214, part of #1175): the HUD's zone accents. An element added here takes a Theme
-- token of the zone the player is in (the "Zone" attribute the server sets on every zone
-- entry) and cross-fades to the next zone's on Motion's "grade" timing, alongside the sky
-- grade; reduced motion and Effects: Lite snap. shared/ZoneTheme keeps text at AA on every
-- step of the fade, so the text role never changes colour while the surfaces move.
--
--   local hud = ZoneHud.mount({ player = player, config = Config, zoneTheme = ZoneTheme,
--       theme = Theme, motion = env.motion, Color3 = Color3 })
--   hud.add(journey, "BackgroundColor3", "skyDeep")
--   hud.add(journeyText, "TextColor3", "text") -- the text that reads on skyDeep
local ZoneHud = {}

export type Role = "sky" | "skyDeep" | "text"

export type Env = {
	player: any, -- the local Player
	config: any, -- the game's Config (zones)
	zoneTheme: any, -- shared/ZoneTheme
	theme: any, -- shared/Theme
	motion: any, -- env.motion
	Color3: any,
}

function ZoneHud.mount(env: Env)
	local targets: { [any]: { [string]: Role } } = {}
	local function current(): any
		return env.zoneTheme.tokens(env.config, env.player:GetAttribute("Zone"))
	end
	local tokens = current()
	local function colour(role: Role): any
		local hex = if role == "text" then env.theme.textOn(tokens, "skyDeep") else tokens[role]
		return env.Color3.fromHex(hex)
	end

	local hud = {}
	-- Paint `instance`'s `property` with the zone's `role` now and on every zone change. The
	-- instance drops out when it is destroyed; `ties` holds each Destroying hook so a hud
	-- torn down while an element survives still disconnects it (#1756).
	local ties: { [any]: any } = {}
	function hud.add(instance: any, property: string, role: Role)
		local props = targets[instance]
		if not props then
			props = {}
			targets[instance] = props
			ties[instance] = instance.Destroying:Once(function()
				targets[instance], ties[instance] = nil, nil
			end)
		end
		props[property] = role
		instance[property] = colour(role)
	end

	local conn = env.player:GetAttributeChangedSignal("Zone"):Connect(function()
		local next_ = current()
		if next_.sky == tokens.sky and next_.skyDeep == tokens.skyDeep then
			return
		end
		tokens = next_
		for instance, props in targets do
			local goal = {}
			for property, role in props do
				goal[property] = colour(role :: Role)
			end
			env.motion.tween(instance, "grade", goal) -- one tween per element, its props together
		end
	end)

	function hud.destroy()
		conn:Disconnect()
		for _, tie in ties do
			tie:Disconnect()
		end
		table.clear(targets)
		table.clear(ties)
	end
	return table.freeze(hud)
end

return table.freeze(ZoneHud)
