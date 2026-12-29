--!strict
-- KiteFade (#1170): kites stop blocking the view, drawn locally and never sent. Each frame, any
-- kite (a workspace Model with a `Flyer` UserId: Kite Rush's PlayerKites builds them) on the
-- sight line to your character, or crowding the camera, eases to shared/KiteView's fade and back
-- when it clears; the saved Other kites / My kite views (Show / Faded / Hide) set its floor, and
-- the critters on its flyer's line (their character's `Pets`) follow it and fade on their own
-- when they block or crowd the view; client/KitePaint
-- draws the transparency. Reduced motion swaps at once. The server, and everyone else's
-- screen, never change. init.client mounts it into env and hands it every AccessibilitySync.

local KiteFade = {}

export type Options = {
	view: any, -- shared/KiteView
	players: any, -- Players: LocalPlayer and GetPlayerByUserId
	workspace: any, -- the kites' parent and CurrentCamera
	gui: any, -- GuiService: ReducedMotionEnabled
	onStep: ((dt: number) -> ()) -> (),
	paint: (root: any, alpha: number) -> (), -- client/KitePaint
	inRun: (() -> boolean)?, -- true while the local player is in a minigame session
}

type Drawn = { alpha: number, painted: number? }

function KiteFade.mount(o: Options)
	local View, saved: any = o.view, {}
	local inRun = o.inRun or function()
		return false
	end
	local drawn: { [any]: Drawn } = setmetatable({}, { __mode = "k" }) :: any

	-- Paint `root` at its entry's alpha, once per change (client/KitePaint).
	local function paint(root: any, entry: Drawn)
		if entry.painted ~= entry.alpha then
			entry.painted = entry.alpha
			o.paint(root, entry.alpha) -- KitePaint paints the root too: a ball critter
		end
	end

	local function watch(root: any): Drawn
		local entry = drawn[root]
		if entry then
			return entry
		end
		local fresh: Drawn = { alpha = 0 }
		drawn[root] = fresh
		root.DescendantAdded:Connect(function() -- a string or streamer added after the build
			fresh.painted = nil
		end)
		return fresh
	end

	local models: { [any]: true } = {}
	local function track(child: any)
		if child:IsA("Model") then
			models[child] = true
		end
	end
	o.workspace.ChildAdded:Connect(track)
	o.workspace.ChildRemoved:Connect(function(child: any)
		models[child] = nil
	end)
	for _, child in o.workspace:GetChildren() do
		track(child)
	end

	o.onStep(function(dt: number)
		local me, camera = o.players.LocalPlayer, o.workspace.CurrentCamera
		local subject = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if not (camera and subject) then
			return
		end
		local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
		local instant = o.gui.ReducedMotionEnabled or saved.reducedMotion == true
		for model in models do
			local id = model:GetAttribute("Flyer")
			local flyer = id and o.players:GetPlayerByUserId(id)
			if not flyer then
				continue
			end
			local mine = flyer == me
			local mode = View.mode(if mine then saved.myKite else saved.otherKites, mine)
			if mine and inRun() then
				mode = "hide" -- a run never flies your kite over its course (#1902 R8)
			end
			local at, size = model:GetBoundingBox()
			local blocking =
				View.blocks(eye, look, subject.Position, at.Position, size.Magnitude / 2)
			local entry = watch(model)
			entry.alpha = View.step(entry.alpha, View.goal(mode, blocking), dt, instant)
			paint(model, entry)
			local pets = flyer.Character and flyer.Character:FindFirstChild("Pets")
			if pets then -- each critter follows its flyer's kite, and fades on its own when it
				-- sits on the sight line or crowds the camera (Persia, 12-27: a critter 5 studs
				-- from the lens filled the screen and its string crossed it)
				for _, pet in pets:GetChildren() do
					if not (pet:IsA("Model") or pet:IsA("BasePart")) then
						continue
					end
					local where, big -- a Model has no Position or Size (Devin, #1627)
					if pet:IsA("Model") then
						local box, extent = pet:GetBoundingBox()
						where, big = box.Position, extent
					else
						where, big = pet.Position, pet.Size
					end
					local near = View.blocks(
						eye,
						look,
						subject.Position,
						where,
						big.Magnitude / 2,
						View.TUNING.petNear
					)
					-- The Critters setting is a floor of its own: Hide hides every critter.
					local own = watch(pet)
					local pick = View.goal(View.mode(saved.critters, false), near)
					own.alpha = math.max(
						entry.alpha,
						View.step(own.alpha, math.max(View.goal(mode, near), pick), dt, instant)
					)
					paint(pet, own)
				end
			end
		end
	end)

	return {
		-- A synced Accessibility.Settings: otherKites, myKite and reducedMotion.
		apply = function(settings: any)
			saved = settings
		end,
	}
end

return table.freeze(KiteFade)
