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
	local targets: { [any]: { [string]: { role: string, paint: any } } } = {}
	local function colour(role: string): any -- role: a Role
		local hex = if role == "onAccent" then env.theme.textOn(tokens, "accent") else tokens[role]
		return env.Color3.fromHex(hex)
	end

	local dress = {}
	-- Paint `instance`'s `property` with `role` now and on every wear(). It drops out when
	-- destroyed, so a rebuilt element leaks nothing, and a property its owner has since
	-- recoloured (a quest fill turning green) is left to the owner at the next wear().
	function dress.add(instance: any, property: string, role: Role)
		local props = targets[instance]
		if not props then
			props = {}
			targets[instance] = props
			instance.Destroying:Once(function()
				targets[instance] = nil
			end)
		end
		local paint = colour(role)
		props[property] = { role = role, paint = paint }
		instance[property] = paint
	end
	-- Cross-fade everything added to `next`; the same accent and kraft is a no-op.
	function dress.wear(next: any)
		if next.accent == tokens.accent and next.kraft == tokens.kraft then
			return
		end
		tokens = next
		for instance, props in targets do
			local goal, any = {}, false
			for property, p in props do
				if instance[property] ~= p.paint then
					props[property] = nil -- its owner moved it: no longer ours to paint
				else
					p.paint = colour(p.role)
					goal[property], any = p.paint, true
				end
			end
			if any then
				env.motion.tween(instance, "grade", goal) -- one tween per element
			else
				targets[instance] = nil
			end
		end
	end
	-- Whether `instance` is dressed (any property), for a mount that scans for new surfaces.
	function dress.has(instance: any): boolean
		return targets[instance] ~= nil
	end
	function dress.tokens(): any
		return tokens
	end
	return table.freeze(dress)
end

return table.freeze(EventDress)
