--!strict
-- WorldGlow (#1143, change 12 of #1131): an outline on the things worth walking to: rare
-- critters flying beside any player, event critters included, and chests this player can claim
-- right now. FxPool holds the Highlights (at most 5); four times a second the nearest five
-- (Glow.pick) wear them and the rest hand theirs back (Glow.swap), so a Highlight's Adornee is
-- swapped, never a new one made.
--
-- Claimable comes from the server, which owns every cooldown and reward: an obby chest whose
-- `Zone` is in ObbyReady, a mesa chest whose `Mesa` index is in MesaReady. The glow is a still
-- outline, so it stays under reduced motion.
local Players = game:GetService("Players")
local Simulator = game:GetService("ReplicatedStorage"):WaitForChild("Simulator")
local Config = require(Simulator.Config)
local EventEgg = require(Simulator.EventEgg)
local Glow = require(Simulator.Glow)
local Rules = require(Simulator.Rules)
local Tokens = require(Simulator.Theme)

local WorldGlow = {}

local PERIOD = 0.25

local function at(thing: Instance): Vector3?
	if thing:IsA("BasePart") then
		return thing.Position
	elseif thing:IsA("Model") then
		return thing:GetPivot().Position
	end
	return nil
end

function WorldGlow.mount(fx: any)
	local me = Players.LocalPlayer
	local collection = EventEgg.collection(Config) -- the inventory's: spec pets and event critters
	local chests: { [BasePart]: boolean } = {}
	local order: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local rare: { [string]: boolean } = {}
	local lit: { [Instance]: Highlight } = {}
	local seen = 0
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "Glows", workspace

	local function found(d: Instance)
		if d:IsA("BasePart") and (d.Name == Rules.OBBY.chest or d:GetAttribute("Mesa") ~= nil) then
			chests[d :: BasePart] = true
		end
	end
	workspace.DescendantAdded:Connect(found)
	for _, d in workspace:GetDescendants() do
		found(d)
	end

	local function claimable(chest: BasePart): boolean
		local mesa = chest:GetAttribute("Mesa")
		local list = me:GetAttribute(if mesa then "MesaReady" else "ObbyReady") :: string?
		local key = tostring(mesa or chest:GetAttribute("Zone"))
		return table.find(string.split(list or "", ","), key) ~= nil
	end
	local function candidate(dist: any, colour: any, thing: Instance, off: Vector3, hex: string)
		dist[thing], colour[thing] = off.Magnitude, hex
		if not order[thing] then
			seen += 1
			order[thing] = seen
		end
	end

	local function refresh()
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		local here = if root and root:IsA("BasePart") then root.Position else nil
		local dist, colour = {}, {}
		for chest in chests do
			if not chest:IsDescendantOf(workspace) then
				chests[chest] = nil -- streamed out; DescendantAdded brings it back
			elseif here and claimable(chest) then
				candidate(dist, colour, chest, chest.Position - here, Tokens.base.premium)
			end
		end
		for _, p in if here then Players:GetPlayers() else {} do
			local pets = p.Character and p.Character:FindFirstChild("Pets")
			for _, pet in if pets then pets:GetChildren() else {} do
				if rare[pet.Name] == nil then
					rare[pet.Name] = Glow.rare(collection, pet.Name)
				end
				local pos = if rare[pet.Name] then at(pet) else nil
				if pos and here then
					candidate(dist, colour, pet, pos - here, Tokens.base.accent)
				end
			end
		end
		local release, lease = Glow.swap(lit, Glow.pick(dist, order))
		for _, thing in release do
			fx.release(lit[thing])
			lit[thing] = nil
		end
		for _, thing in lease do -- nearest first, should another lane hold some of the five
			local hl = fx.lease("highlight")
			if not hl then
				break
			end
			local c = Color3.fromHex(colour[thing])
			hl.FillColor, hl.OutlineColor, hl.FillTransparency = c, c, 0.82
			hl.OutlineTransparency, hl.DepthMode = 0, Enum.HighlightDepthMode.Occluded
			hl.Adornee, hl.Parent, lit[thing] = thing, folder, hl
		end
	end
	task.spawn(function()
		while true do
			task.wait(PERIOD)
			refresh()
		end
	end)
end

return WorldGlow
