--!strict
-- Stage (#1198): the transparent Frame in the HUD ScreenGui that every HUD element sits in,
-- centred, sized and UIScale'd by shared/Stage.fit; Layers hands it out as get("HUD"). One
-- connection refits it on a resize or rotation, living as long as the never-reset ScreenGui.
-- Panels and FX stay unscaled: their coin, confetti and canvas maths is in screen pixels.

local Stage = {}

export type Env = {
	Instance: any,
	UDim2: any,
	Vector2: any,
	fit: (w: number, h: number, layoutScale: number) -> any, -- shared/Stage.fit
	scale: (viewport: any) -> number, -- shared/Stage.scale: the phone layout scaled up
}

function Stage.mount(env: Env, layer: any): any
	local frame = env.Instance.new("Frame")
	frame.Name, frame.BackgroundTransparency = "Stage", 1
	local mid = env.UDim2.fromScale(0.5, 0.5) -- device-check: ignore (the box; its slots use Fit)
	frame.AnchorPoint, frame.Position = env.Vector2.new(0.5, 0.5), mid
	local ui = env.Instance.new("UIScale")
	ui.Name, ui.Parent = "LayoutScale", frame
	local function refit()
		local area = layer.AbsoluteSize
		local box = env.fit(area.X, area.Y, env.scale(area))
		local size = env.UDim2.fromScale(box.width, box.height) -- device-check: ignore (the box)
		frame.Size, ui.Scale = size, box.scale
	end
	layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	refit()
	frame.Parent = layer
	return frame
end

return table.freeze(Stage)
