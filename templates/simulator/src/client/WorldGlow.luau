--!strict
-- WorldGlow (#1143, change 12 of #1131): an outline on the things worth walking to: rare
-- critters flying beside any player, and chests this player can claim right now. FxPool holds
-- the Highlights (at most 5); four times a second the nearest five (shared/Glow) wear them and
-- the rest hand theirs back, so a Highlight's Adornee is swapped, never a new one made.
--
-- Claimable: an obby chest whose zone is in the server's ObbyReady attribute (its cooldown is
-- the server's), or a mesa chest not yet opened this visit (DuneSync "chest" opens the nearest).
-- The glow is a still outline, so it stays under reduced motion; the server owns every reward.
local Players = game:GetService("Players")
local Simulator = game:GetService("ReplicatedStorage"):WaitForChild("Simulator")
local Config = require(Simulator.Config)
local Glow = require(Simulator.Glow)
local Rules = require(Simulator.Rules)
local Tokens = require(Simulator.Theme)

local WorldGlow = {}

local PERIOD = 0.25
local MESA = "MesaChest" -- server/DuneWorld's chest part

local function at(thing: Instance): Vector3?
	if thing:IsA("BasePart") then
		return thing.Position
	elseif thing:IsA("Model") then
		return thing:GetPivot().Position
	end
	return nil
end

function WorldGlow.mount(fx: any, remotes: Instance, dune: boolean?)
	local me = Players.LocalPlayer
	local chests: { [BasePart]: boolean } = {}
	local opened: { [BasePart]: boolean } = {}
	local order: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local rare: { [string]: boolean } = {}
	local lit: { [Instance]: Highlight } = {}
	local seen = 0
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "Glows", workspace

	local function first(thing: Instance): number
		if not order[thing] then
			seen += 1
			order[thing] = seen
		end
		return order[thing]
	end
	local function found(d: Instance)
		if (d.Name == Rules.OBBY.chest or d.Name == MESA) and d:IsA("BasePart") then
			chests[d :: BasePart] = true
		end
	end
	workspace.DescendantAdded:Connect(found)
	for _, d in workspace:GetDescendants() do
		found(d)
	end

	local function root(): BasePart?
		local r = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		return if r and r:IsA("BasePart") then r else nil
	end
	-- The dune place's DuneSync says when a mesa chest paid: the nearest unopened one opened.
	task.spawn(function()
		local sync = if dune then remotes:WaitForChild("DuneSync", 30) else nil
		if not (sync and sync:IsA("RemoteEvent")) then
			return
		end
		(sync :: RemoteEvent).OnClientEvent:Connect(function(kind: string)
			local r = root()
			if kind ~= "chest" or not r then
				return
			end
			local here, best, near = (r :: BasePart).Position, nil, math.huge
			for chest in chests do
				local d = (chest.Position - here).Magnitude
				if chest.Name == MESA and not opened[chest] and d < near then
					best, near = chest, d
				end
			end
			if best then
				opened[best] = true
			end
		end)
	end)

	local function claimable(chest: BasePart): boolean
		if chest.Name == MESA then
			return not opened[chest]
		end
		local zones = string.split((me:GetAttribute("ObbyReady") :: string?) or "", ",")
		return table.find(zones, chest:GetAttribute("Zone") :: string) ~= nil
	end

	local function refresh()
		local r = root()
		local dist, colour = {}, {}
		for chest in chests do
			if not chest:IsDescendantOf(workspace) then
				chests[chest], opened[chest] = nil, nil -- streamed out; DescendantAdded brings it back
			elseif r and claimable(chest) then
				dist[chest], colour[chest] =
					(chest.Position - r.Position).Magnitude, Tokens.base.premium
				first(chest)
			end
		end
		for _, p in Players:GetPlayers() do
			local pets = r and p.Character and p.Character:FindFirstChild("Pets")
			for _, pet in if pets then pets:GetChildren() else {} do
				if rare[pet.Name] == nil then
					rare[pet.Name] = Glow.rare(Config, pet.Name)
				end
				local pos = if rare[pet.Name] then at(pet) else nil
				if pos and r then
					dist[pet], colour[pet] = (pos - r.Position).Magnitude, Tokens.base.accent
					first(pet)
				end
			end
		end
		local picked, want = Glow.pick(dist, order), {}
		for _, thing in picked do
			want[thing] = true
		end
		for thing, hl in lit do
			if not want[thing] then
				lit[thing] = nil
				fx.release(hl)
			end
		end
		for _, thing in picked do -- nearest first, should another lane hold some of the five
			local hl = lit[thing] or fx.lease("highlight")
			if hl and not lit[thing] then
				local c = Color3.fromHex(colour[thing])
				hl.FillColor, hl.OutlineColor, hl.FillTransparency = c, c, 0.82
				hl.OutlineTransparency, hl.DepthMode = 0, Enum.HighlightDepthMode.Occluded
				hl.Adornee, hl.Parent, lit[thing] = thing, folder, hl
			end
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
