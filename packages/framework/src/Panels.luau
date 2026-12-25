--!strict
-- One menu panel at a time (#722): every panel starts closed, and when one opens, by its menu
-- button, a key or a gamepad binding, the others close. `watch(root, fn)` calls fn after the
-- root's Visible changes (the client passes GetPropertyChangedSignal), so specs use fakes.

local Panels = {}

-- Opens `name` and closes the rest, or closes it when it is already open.
function Panels.toggle(roots: { [string]: any }, name: string)
	local open = not roots[name].Visible
	for other, root in roots do
		root.Visible = open and other == name
	end
end

-- Closes every panel now and keeps at most one open from then on.
function Panels.exclusive(roots: { [string]: any }, watch: (root: any, fn: () -> ()) -> ())
	for name, root in roots do
		root.Visible = false
		watch(root, function()
			if not root.Visible then
				return
			end
			for other, rest in roots do
				if other ~= name then
					rest.Visible = false
				end
			end
		end)
	end
end

return Panels
