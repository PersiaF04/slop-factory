-- Boot harness, part 3 (#1756): the instance surface @lune/roblox leaves out. `globals` holds
-- the Roblox globals scripts call (an Instance.new that fills engine-computed properties, the
-- missing datatypes, Enum with newer members); `install` adds methods on instance classes.
local roblox = require("@lune/roblox") :: any
local Signals = require("./Signals")

local Instances = {}

-- Engine-computed properties with no default in @lune/roblox, set on each new instance.
local v2 = roblox.Vector2.new
local COMPUTED = {
	AbsoluteSize = v2(200, 100),
	AbsolutePosition = v2(0, 0),
	AbsoluteRotation = 0,
	AbsoluteContentSize = v2(200, 100),
	AbsoluteCanvasSize = v2(200, 100),
	AbsoluteWindowSize = v2(200, 100),
	AbsoluteCellSize = v2(50, 50),
	AbsoluteCellCount = v2(4, 2),
	TextBounds = v2(80, 20),
	TextFits = true,
	ContentText = "",
	Asset = "",
	TimeLength = 1,
	IsPlaying = false,
	IsLoaded = true,
	WorldPivot = roblox.CFrame.new(),
	Position = roblox.Vector3.new(), -- derived from CFrame in Roblox; a plain default here
	Orientation = roblox.Vector3.new(),
}
local function new(class: string, parent: any?): any
	local inst = roblox.Instance.new(class)
	for name, value in COMPUTED do
		pcall(function()
			inst[name] = value
		end)
	end
	inst.Parent = parent
	return inst
end

-- Enum, plus members newer than @lune/roblox's database (scripts compare them by name).
local NEWER = {
	PreferredInput = { Touch = 0, KeyboardAndMouse = 1, Gamepad = 2 },
	ContentSourceType = { None = 0, Uri = 1, Object = 2 },
}
for enum, items in NEWER do
	for name in items do
		items[name] = { Name = name, EnumType = enum }
	end
end
Instances.Enum = setmetatable(NEWER, {
	__index = function(_, name: string)
		return roblox.Enum[name]
	end,
})

local function params(): any
	return { FilterDescendantsInstances = {}, AddToFilter = function() end }
end
local Random = {}
Random.__index = Random
function Random:NextNumber(lo: number?, hi: number?): number
	return (lo or 0) + math.random() * ((hi or 1) - (lo or 0))
end
function Random:NextInteger(lo: number, hi: number): number
	return math.random(lo, hi)
end
Instances.globals = {
	Instance = table.freeze({ new = new }),
	Enum = Instances.Enum,
	RaycastParams = { new = params },
	OverlapParams = { new = params },
	Random = {
		new = function()
			return setmetatable({}, Random)
		end,
	},
	TweenInfo = {
		new = function(time: number?, style: any?, direction: any?)
			return { Time = time or 1, EasingStyle = style, EasingDirection = direction }
		end,
	},
}

-- Methods that only need to answer: "Class.Method" = the value they return (NONE: nil).
local NONE = {}
local ANSWERS = {
	["Workspace.Raycast"] = NONE,
	["Workspace.Spherecast"] = NONE,
	["Workspace.GetPartBoundsInBox"] = {},
	["Workspace.GetRealPhysicsFPS"] = 60,
	["Model.GetExtentsSize"] = roblox.Vector3.new(4, 4, 4),
	["Sound.Play"] = NONE,
	["Sound.Stop"] = NONE,
	["Sound.Pause"] = NONE,
	["Sound.Resume"] = NONE,
	["AudioPlayer.Play"] = NONE,
	["AudioPlayer.Stop"] = NONE,
}

local function pivot(inst: any): any
	return inst:GetAttribute("__pivot") or roblox.CFrame.new()
end

-- Once per process, outside a require (Lune panics on implement* inside one).
local installed = false
function Instances.install()
	if installed then
		return
	end
	installed = true
	local method = roblox.implementMethod
	for key, value in ANSWERS do
		local class, name = string.match(key, "^(%w+)%.(%w+)$")
		method(class, name, function()
			return if value == NONE then nil else value
		end)
	end
	method("Workspace", "GetServerTimeNow", os.time)
	-- A part's pivot is its CFrame; a model's moves its parts with it.
	method("PVInstance", "GetPivot", function(inst)
		return if inst:IsA("BasePart") then inst.CFrame else pivot(inst)
	end)
	method("PVInstance", "PivotTo", function(inst, cf)
		if inst:IsA("BasePart") then
			inst.CFrame = cf
			return
		end
		local delta = cf * pivot(inst):Inverse()
		for _, part in inst:GetDescendants() do
			if part:IsA("BasePart") then
				part.CFrame = delta * part.CFrame
			end
		end
		inst:SetAttribute("__pivot", cf)
	end)
	method("Model", "GetBoundingBox", function(model)
		return model:GetPivot(), roblox.Vector3.new(4, 4, 4)
	end)
	method("Model", "GetScale", function(model)
		return model:GetAttribute("__scale") or 1
	end)
	method("Model", "ScaleTo", function(model, scale)
		model:SetAttribute("__scale", scale)
	end)
	method("Workspace", "BulkMoveTo", function(_, parts, cframes)
		for i, part in parts do
			part.CFrame = cframes[i]
		end
	end)
	-- A tween lands its goal on Play, so a goal property the instance lacks fails the boot.
	method("TweenService", "Create", function(_, inst, _, goal)
		local tween = { Cancel = function() end, Completed = Signals.get(inst, "Completed") }
		tween.Pause = tween.Cancel
		function tween.Play()
			for key, value in goal do
				inst[key] = value
			end
		end
		return tween
	end)
	for _, class in { "ImageLabel", "ImageButton" } do
		roblox.implementProperty(class, "ImageContent", function(image)
			local kind = if image.Image == "" then "None" else "Uri"
			return { SourceType = Instances.Enum.ContentSourceType[kind], Uri = image.Image }
		end, function(image, content)
			image.Image = content.Uri or ""
		end)
	end
end

return Instances
