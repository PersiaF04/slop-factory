--!strict
-- EventDress (#1145, change 14 of #1131): the HUD's event wardrobe. An element added here
-- takes a role from the tokens the HUD wears (Theme.base, or a weekend event's derived
-- tokens from shared/EventLook) and cross-fades on Motion's "grade" timing when wear()
-- switches them; reduced motion and Effects: Lite snap. Components never change: the mount
-- that builds them adds their accent surfaces here, so an event restyles them from outside.
--
--   local dress = EventDress.mount({ motion = env.motion, Color3 = Color3, theme = Tokens })
--   dress.add(button, "BackgroundColor3", "accent"); dress.add(label, "TextColor3", "onAccent")
--   dress.wear(EventLook.state(...).tokens)
local EventDress = {}

export type Role = "accent" | "kraft" | "onAccent"

function EventDress.mount(env: { motion: any, Color3: any, theme: any })
	local tokens = env.theme.base
	local targets: { [any]: { [string]: string } } = {} -- instance -> property -> Role
	local function colour(role: string): any -- role: a Role
		local hex = if role == "onAccent" then env.theme.textOn(tokens, "accent") else tokens[role]
		return env.Color3.fromHex(hex)
	end

	local dress = {}
	-- Paint `instance`'s `property` with `role` now and on every wear(). It drops out when
	-- destroyed, so a rebuilt element leaks nothing.
	function dress.add(instance: any, property: string, role: Role)
		local props = targets[instance]
		if not props then
			props = {}
			targets[instance] = props
			instance.Destroying:Once(function()
				targets[instance] = nil
			end)
		end
		props[property] = role
		instance[property] = colour(role)
	end
	-- Cross-fade everything added to `next`; the same accent and kraft is a no-op.
	function dress.wear(next: any)
		if next.accent == tokens.accent and next.kraft == tokens.kraft then
			return
		end
		tokens = next
		for instance, props in targets do
			local goal = {}
			for property, role in props do
				goal[property] = colour(role)
			end
			env.motion.tween(instance, "grade", goal) -- one tween per element
		end
	end
	function dress.tokens(): any
		return tokens
	end
	return table.freeze(dress)
end

return table.freeze(EventDress)
