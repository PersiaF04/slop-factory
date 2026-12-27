--!strict
-- Simulator HUD skin (#722): every node under the HUD, the framework panels' included, gets
-- one font, a type scale from 14 to the preset's title size, one corner radius (existing
-- corners too) and dark themed surfaces under white text. Only default-grey surfaces are
-- repainted, so status colours and transparency stay. Pure: `env` makes child instances and
-- converts values, so a Lune spec skins fake nodes.

local Theme = require("./Theme")

local Skin = {}

-- Theme tokens without the "#" (#1132): the values the #722 skin always had.
Skin.INK = Theme.base.chalk:sub(2) -- text, on every surface below at >= 4.5:1
Skin.BUTTON = Theme.base.skyDeep:sub(2)
Skin.PANEL = Theme.base.ink:sub(2)
Skin.GREY = "a3a2a5" -- Roblox's default BackgroundColor3
Skin.MIN_TEXT = 14

-- font and corner are the runtime values (Enum.Font, UDim); title is the max text size.
export type Look = { font: any, corner: any, title: number }
export type Env = {
	new: (className: string, parent: any) -> any,
	color: (hex: string) -> any,
	hex: (value: any) -> string,
}

-- Nodes with text. Keyed by ClassName: this module styles buttons, it never creates one.
local TEXT = { TextLabel = true, TextButton = true }

function Skin.apply(node: any, look: Look, env: Env)
	local button = node:IsA("GuiButton")
	local text = TEXT[node.ClassName] == true
	local surface = text or button or node:IsA("Frame") or node:IsA("ScrollingFrame")
	if not surface then
		return
	end
	if text then
		node.Font, node.TextColor3 = look.font, env.color(Skin.INK)
		local fit = node:FindFirstChildOfClass("UITextSizeConstraint")
			or env.new("UITextSizeConstraint", node)
		fit.MinTextSize = math.max(fit.MinTextSize, Skin.MIN_TEXT)
		fit.MaxTextSize = look.title
	end
	if string.lower(env.hex(node.BackgroundColor3)) == Skin.GREY then
		node.BackgroundColor3 = env.color(if button then Skin.BUTTON else Skin.PANEL)
	end
	node.BorderSizePixel = 0
	local corner = node:FindFirstChildOfClass("UICorner") or env.new("UICorner", node)
	corner.CornerRadius = look.corner
end

return Skin
