--!strict
-- The Sky Lift (#981): while the Iron Sovereign's fortress hangs over the Patchwork Sky, an
-- updraft pad beside the hub's HatchStation carries whoever steps on it up onto the fortress
-- deck, the raid's ground and the top of the chunks' glide chain. `landing` and `build` are
-- pure over `rbx` (Lune specs); `run` checks every POLL seconds, like the egg station.
local SkyLift = {}

SkyLift.POLL = 2
SkyLift.COOLDOWN = 3 -- seconds before the same player rides again
SkyLift.FRONT = 40 -- studs in front (+Z) of the deck's centre: clear of the Sovereign

-- Where a rider lands: just over the deck, in front of the Sovereign, facing the chunks.
function SkyLift.landing(rbx: any, deck: any): any
	return deck * rbx.CFrame.new(0, 5, SkyLift.FRONT) * rbx.CFrame.Angles(0, math.pi, 0)
end

-- A neon stitch-green pad (its base at `at`) under a tall, see-through purple updraft.
function SkyLift.build(rbx: any, at: any): any
	local v, cf = rbx.Vector3.new, rbx.CFrame.new
	local model = rbx.Instance.new("Model")
	model.Name = "SkyLift"
	local function block(name: string, size: any, there: any, rgb: { number }): any
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, at * there
		part.Color, part.Material =
			rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3]), rbx.Enum.Material.Neon
		part.Parent = model
		return part
	end
	model.PrimaryPart = block("Pad", v(10, 1, 10), cf(0, 0.5, 0), { 120, 255, 140 })
	local draft = block("Updraft", v(8, 40, 8), cf(0, 21, 0), { 190, 90, 255 })
	draft.CanCollide, draft.CanTouch, draft.CastShadow, draft.Transparency =
		false, false, false, 0.8
	return model
end

-- Server wiring: the lift stands at `beside()` while a SovereignFortress is in the workspace.
function SkyLift.run(rbx: any, beside: () -> any?)
	local CollectionService, Players =
		game:GetService("CollectionService"), game:GetService("Players")
	local rode: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	task.spawn(function()
		local lift: Model? = nil
		while true do
			local fortress = CollectionService:GetTagged("SovereignFortress")[1]
			fortress = if fortress and fortress:IsDescendantOf(workspace) then fortress else nil
			if lift and not fortress then
				lift:Destroy()
				lift = nil
			end
			local at = fortress and not lift and beside()
			if at then
				local built = SkyLift.build(rbx, at)
				built.Parent, lift = workspace, built
				built.PrimaryPart.Touched:Connect(function(hit)
					local character = hit.Parent
					local player = character and Players:GetPlayerFromCharacter(character)
					local now, keep =
						os.clock(), CollectionService:GetTagged("SovereignFortress")[1]
					if
						player
						and keep
						and now - (rode[player] or -math.huge) >= SkyLift.COOLDOWN
					then
						rode[player] = now
						local rider: Model = character :: Model
						rider:PivotTo(SkyLift.landing(rbx, (keep :: Model):GetPivot()))
					end
				end)
			end
			task.wait(SkyLift.POLL)
		end
	end)
end

return SkyLift
