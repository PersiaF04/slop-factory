--!strict
-- Patchwork Sky quest hooks (#981): the Tempest questline's glideChunk and beacons steps.
-- `step` and `beacon` are pure (Lune specs) over one player's flight state; `wire` polls
-- each player's ground on the server and listens on the chunks' Beacons.
local Flight = {}

Flight.POLL = 0.25 -- seconds between ground checks
Flight.DEBOUNCE = 5 -- seconds between glideChunk credits for one player

export type State = { from: any?, air: boolean, chain: number, last: any?, glided: number }

function Flight.new(): State
	return { from = nil, air = false, chain = 0, last = nil, glided = -math.huge }
end

-- One ground check. `place` is the chunk or island underfoot (nil on a seam or other ground).
-- Returns true when an airborne player just arrived on a different place than they left.
-- Any landing ends the beacon chain.
function Flight.step(s: State, grounded: boolean, place: any?, now: number): boolean
	if not grounded then
		s.air = true
		return false
	end
	local hop = s.air
		and place ~= nil
		and s.from ~= nil
		and place ~= s.from
		and now - s.glided >= Flight.DEBOUNCE
	if hop then
		s.glided = now
	end
	s.air, s.from, s.chain, s.last = false, place or s.from, 0, nil
	return hop
end

-- A Beacon touch. It counts while the player is in the air and hasn't landed since their last
-- beacon; touching that same beacon again doesn't count until they land.
function Flight.beacon(s: State, beacon: any, grounded: boolean): boolean
	if grounded or beacon == s.last then
		return false
	end
	s.last, s.chain = beacon, s.chain + 1
	return true
end

-- The chunk or island `part` is on: its PatchworkChunk model, or the list of roots that one
-- island moves as (Patchwork.find's `models`), or nil on a seam or other ground.
function Flight.place(part: Instance, models: { [string]: { any } }): any?
	local chunk = part:FindFirstAncestorWhichIsA("Model")
	if chunk and chunk:HasTag("PatchworkChunk") then
		return chunk
	end
	for _, roots in models do
		for _, root in roots do
			if part:IsDescendantOf(root) then
				return roots
			end
		end
	end
	return nil
end

-- Server wiring while the sky is on. `models()` gives each island's moving roots; `progress(player,
-- kind)` feeds the quest hook.
function Flight.wire(
	watch: any,
	models: () -> { [string]: { any } },
	progress: (Player, string) -> ()
)
	local Players = game:GetService("Players")
	local states: { [Player]: State } = {}
	local wired: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function state(player: Player): State
		states[player] = states[player] or Flight.new()
		return states[player]
	end
	local function grounded(player: Player): boolean
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		return humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
	end
	local function hook(sky: Instance)
		for _, beacon in sky:GetDescendants() do
			if beacon.Name == "Beacon" and beacon:IsA("BasePart") and not wired[beacon] then
				wired[beacon] = true
				beacon.Touched:Connect(function(hit)
					local player = Players:GetPlayerFromCharacter(hit.Parent)
					if player and Flight.beacon(state(player), beacon, grounded(player)) then
						progress(player, "beacons")
					end
				end)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	task.spawn(function()
		while true do
			local sky = watch.on() and workspace:FindFirstChild("PatchworkSky")
			if sky then
				hook(sky)
				for _, player in Players:GetPlayers() do
					local root = player.Character
						and player.Character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						local on = grounded(player)
						params.FilterDescendantsInstances = { player.Character :: Instance }
						local hit = on
							and workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params)
						local place = hit and Flight.place(hit.Instance, models())
						if Flight.step(state(player), on, place, os.clock()) then
							progress(player, "glideChunk")
						end
					end
				end
			end
			task.wait(Flight.POLL)
		end
	end)
end

return Flight
