-- Fake engine instances for client ui specs (#1167): plain tables with a Parent, children,
-- signals that specs fire by hand, and the few methods the Kite Dive modules call. Datatypes
-- (Vector3, Color3, UDim2, Enum...) come from @lune/roblox, which has no instance events.
local roblox = require("@lune/roblox")

local FakeUi = {}

function FakeUi.signal()
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		return {
			Disconnect = function()
				table.remove(self.fns, table.find(self.fns, fn) or #self.fns + 1)
			end,
		}
	end
	function s:Fire(...)
		for _, fn in table.clone(self.fns) do
			fn(...)
		end
	end
	return s
end

-- A world of fakes: `rbx` is the engine table modules take; `made` every instance created.
function FakeUi.world()
	local made = {}
	local function instance(class: string): any
		local node = {
			ClassName = class,
			Name = class,
			Activated = FakeUi.signal(),
			OnClientEvent = FakeUi.signal(),
			Changed = FakeUi.signal(), -- a NumberValue's tween driver, fired by hand

			played = 0,
			emitted = {},
		}
		function node:GetChildren()
			local list = {}
			for _, other in made do
				if other.Parent == self then
					table.insert(list, other)
				end
			end
			return list
		end
		function node:FindFirstChild(name)
			for _, other in made do
				if other.Parent == self and other.Name == name then
					return other
				end
			end
			return nil
		end
		function node:FindFirstChildOfClass(c)
			for _, other in made do
				if other.Parent == self and other.ClassName == c then
					return other
				end
			end
			return nil
		end
		function node:SetAttribute(name, value)
			(node._attrs or (function()
				node._attrs = {}
				return node._attrs
			end)())[name] =
				value
		end
		function node:GetAttribute(name)
			return node._attrs and node._attrs[name]
		end
		function node:Destroy()
			self.Parent, self.destroyed = nil, true
		end
		function node:Play()
			self.played += 1
		end
		table.insert(made, node)
		return node
	end
	local rbx = {
		Instance = { new = instance },
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		Rect = roblox.Rect,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Enum = roblox.Enum,
		Font = roblox.Font,
		NumberSequence = roblox.NumberSequence,
		NumberRange = roblox.NumberRange,
		ColorSequence = roblox.ColorSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		TweenInfo = {
			new = function(t: number)
				return { Time = t }
			end,
		}, -- lune lacks TweenInfo
	}
	return rbx, made, instance
end

-- Every instance of `class` in `made` (optionally only those still parented).
function FakeUi.all(made: { any }, class: string, parented: boolean?): { any }
	local list = {}
	for _, node in made do
		if node.ClassName == class and (not parented or node.Parent ~= nil) then
			table.insert(list, node)
		end
	end
	return list
end

return FakeUi
