--!strict
-- JumpSkin (#1199): Roblox's own touch jump button, dressed in paper. The PlayerModule still
-- draws, places and handles it (Slots keeps every HUD button clear of it); this hides its stock
-- sheet art and lays the shared/Icons jump medallion on it, ink rim and shadow included. A
-- touch sinks the medallion onto its shadow and the release springs it back with a paper
-- wobble, all through Motion, so reduced motion and Effects: Lite snap. One skin per button
-- (the PlayerModule rebuilds it when the touch controls change); the skin's frames are its
-- children, so they go with it, and nothing runs per frame.
--
--   local stop = require(script.ui.JumpSkin).mount({ rbx = env.rbx, motion = motion,
--   	theme = Theme, icons = Icons, iconArt = IconArt, pad = ThumbPad, root = playerGui })

local JumpSkin = {}

JumpSkin.NAME = "PaperJump"

export type Deps = {
	rbx: any, -- Instance/UDim2/UDim/Vector2/Color3/ColorSequence/Enum
	motion: any, -- env.motion: enabled, tween, scale
	theme: any, -- shared/Theme
	icons: any, -- shared/Icons
	iconArt: any, -- client/ui/IconArt
	pad: any, -- shared/ThumbPad
	root: any, -- the PlayerGui
	spawn: any?, -- task.spawn and task.wait: set, the button centres under the tile column
	wait: any?,
}

-- Centre the jump button under the right-hand tile column (Persia, 12-27).
local function align(deps: Deps, button: any)
	local spawn, wait = deps.spawn, deps.wait
	if not (spawn and wait) then
		return
	end
	-- Cast past the guard: this solver does not narrow `any?` on an early return.
	local run, pause = spawn :: (() -> ()) -> (), wait :: (seconds: number) -> ()
	run(function()
		local pg = button:FindFirstAncestorOfClass("PlayerGui")
		while button.Parent and pg do
			local stack = pg:FindFirstChild("ActionStack", true)
			local tile = stack and stack:FindFirstChildWhichIsA("GuiObject")
			if tile then
				local x = tile.AbsolutePosition.X + tile.AbsoluteSize.X / 2
				local left = x - button.Parent.AbsolutePosition.X - button.AbsoluteSize.X / 2
				local y = button.Position.Y
				local want = UDim2.new(0, math.round(left), y.Scale, y.Offset) -- device-check: ignore (under a tile)
				if button.Position ~= want then
					button.Position = want
				end
			end
			pause(1)
		end
	end)
end

-- Dresses one jump button (again on the same button does nothing); returns the medallion.
function JumpSkin.skin(deps: Deps, button: any): any
	local found = button:FindFirstChild(JumpSkin.NAME)
	if found then
		return found
	end
	align(deps, button)
	local rbx, pad = deps.rbx, deps.pad
	local UDim2 = rbx.UDim2
	button.ImageTransparency = 1 -- the stock art; the PlayerModule keeps swapping its sheet rect
	local holder = rbx.Instance.new("Frame")
	holder.Name, holder.BackgroundTransparency, holder.Active = JumpSkin.NAME, 1, false
	holder.AnchorPoint, holder.Size = rbx.Vector2.new(0.5, 0.5), UDim2.fromScale(pad.ART, pad.ART)
	local rest, down = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.5, 0.5 + pad.SINK)
	holder.Position = rest -- device-check: ignore (art centred on the PlayerModule's button)
	local art = { rbx = rbx, motion = deps.motion, theme = deps.theme }
	local icon = deps.iconArt.new(art, deps.icons.ART.jump)
	icon.frame.Size, icon.frame.Parent = UDim2.fromScale(1, 1), holder
	holder.Parent = button

	local touch = rbx.Enum.UserInputType.Touch -- the PlayerModule jumps on touch alone
	button.InputBegan:Connect(function(input)
		if input.UserInputType == touch then
			deps.motion.tween(holder, "press", { Position = down })
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == touch then
			deps.motion.tween(holder, "rest", { Position = rest })
			icon.wobble()
		end
	end)
	return holder
end

-- Skins the jump button now and every one the PlayerModule builds later; returns a disconnect.
function JumpSkin.mount(deps: Deps): () -> ()
	local pad, leaf = deps.pad, deps.pad.JUMP[#deps.pad.JUMP]
	local frame = pad.JUMP[#pad.JUMP - 1] -- the TouchControlFrame the button sits in
	local function try()
		local button = pad.find(deps.root, pad.JUMP)
		if button then
			JumpSkin.skin(deps, button)
		end
	end
	try()
	local c = deps.root.DescendantAdded:Connect(function(node)
		-- The new button itself: a search from the root finds the first TouchGui's, already
		-- dressed, and left a rebuilt one in stock art beside the skin (Persia, 12-27).
		if node.Name == leaf and node.Parent and node.Parent.Name == frame then
			JumpSkin.skin(deps, node)
		end
	end)
	return function()
		c:Disconnect()
	end
end

return table.freeze(JumpSkin)
