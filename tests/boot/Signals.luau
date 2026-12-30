-- Boot harness, part 2 (#1756): Roblox's events, which @lune/roblox leaves out, installed on
-- its Instance classes as signals. They connect and fire through the boot's scheduler (so a
-- handler's error is kept) but never fire on their own: a boot runs the mount path, not play.
local roblox = require("@lune/roblox") :: any

local Signals = {}
Signals.spawn = nil :: any
local Signal = {}
Signal.__index = Signal
function Signal:Connect(fn: any): any
	table.insert(self.fns, fn)
	local connection = { Connected = true }
	function connection.Disconnect()
		connection.Connected = false
	end
	connection.Destroy = connection.Disconnect
	return connection
end
Signal.Once, Signal.ConnectParallel = Signal.Connect, Signal.Connect
function Signal:Wait(): ...any
	return coroutine.yield() -- parks for good: nothing fires on its own
end
function Signal:Fire(...: any)
	for _, fn in self.fns do
		Signals.spawn(fn, ...)
	end
end

-- Lune hands out a new userdata per access, so a signal keys on an id attribute.
local signals, ids = {}, 0
function Signals.get(inst: any, name: string): any
	local id = inst:GetAttribute("__boot")
	if not id then
		ids += 1
		id = ids
		inst:SetAttribute("__boot", id)
	end
	local key = `{id}.{name}`
	signals[key] = signals[key] or setmetatable({ fns = {} }, Signal)
	return signals[key]
end

-- Forgets every signal and callback, so a finished boot's place and handlers can be freed.
-- Ids keep counting: an instance from an earlier boot can't reach a new boot's signals.
function Signals.reset()
	table.clear(signals)
end

-- Installs `names` (space-separated) as events on `class` and its subclasses. Call outside a
-- require: Lune panics on implementProperty inside one.
function Signals.events(class: string, names: string)
	for _, name in string.split(names, " ") do
		roblox.implementProperty(class, name, function(inst)
			return Signals.get(inst, name)
		end)
	end
end

-- Every instance's and GUI object's events and the changed-signal methods; the services'
-- events come with the rest of their surface (Engine, part 3).
local installed = false
function Signals.install(spawn: any)
	Signals.spawn = spawn -- the boot scheduler's, so a handler's error is kept
	if installed then
		return
	end
	installed = true
	Signals.events(
		"Instance",
		"AncestryChanged AttributeChanged Changed ChildAdded ChildRemoved DescendantAdded DescendantRemoving Destroying"
	)
	Signals.events(
		"GuiObject",
		"InputBegan InputChanged InputEnded MouseEnter MouseLeave MouseMoved SelectionGained SelectionLost TouchLongPress TouchPan TouchPinch TouchTap"
	)
	Signals.events(
		"GuiButton",
		"Activated MouseButton1Click MouseButton1Down MouseButton1Up MouseButton2Click"
	)
	Signals.events("TextBox", "FocusLost Focused")
	Signals.events("BindableEvent", "Event")
	for kind, method in { prop = "GetPropertyChangedSignal", attr = "GetAttributeChangedSignal" } do
		roblox.implementMethod("Instance", method, function(inst, name)
			return Signals.get(inst, `{kind}.{name}`)
		end)
	end
	roblox.implementMethod("BindableEvent", "Fire", function(event, ...)
		Signals.get(event, "Event"):Fire(...)
	end)
end

return Signals
