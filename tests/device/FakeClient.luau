--!strict
-- Fake Instances for client-panel specs: nodes keep a property bag, children in creation
-- order, an Activated signal each and Roblox-style child access. `ui` mirrors the
-- swappable ui table framework panels use, so a spec mounts a panel without Roblox.
-- `cas` is a ContextActionService slice for device/Actions bindings.

local FakeClient = {}

function FakeClient.signal()
	local signal = { fns = {} }
	function signal:Connect(fn)
		table.insert(self.fns, fn)
		return {
			Disconnect = function()
				local i = table.find(self.fns, fn)
				if i then
					table.remove(self.fns, i)
				end
			end,
		}
	end
	function signal:Fire(...)
		for _, fn in self.fns do
			fn(...)
		end
	end
	return signal
end

function FakeClient.make(className: string, props: { [string]: any }?, parent: any): any
	local node = { _class = className, _children = {}, Activated = FakeClient.signal() }
	for key, value in props or {} do
		node[key] = value
	end
	function node:GetChildren()
		return self._children
	end
	function node:Destroy()
		for i, child in parent._children do
			if child == self then
				table.remove(parent._children, i)
			end
		end
	end
	node.Parent = parent
	if parent then
		table.insert(parent._children, node)
	end
	return node
end

local function vec(x: number, y: number)
	return { x = x, y = y }
end

FakeClient.ui = {
	scale = vec,
	udim = vec,
	vec = vec,
	enum = function(set: string, name: string)
		return `{set}.{name}`
	end,
	make = FakeClient.make,
	clear = function(parent: any)
		for _, child in table.clone(parent:GetChildren()) do
			child:Destroy()
		end
	end,
}

function FakeClient.cas(bound: { [string]: any })
	return {
		BindAction = function(_, name, fn)
			bound[name] = fn
		end,
		SetTitle = function() end,
		UnbindAction = function() end,
	}
end

return FakeClient
