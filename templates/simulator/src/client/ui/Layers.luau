--!strict
-- Layers (#1133, the #1131 UI contract): the simulator's ScreenGuis, back to front, so every
-- client/ui module draws on the right one instead of making its own.
--
--   Background  full-bleed (ScreenInsets None): sky and paper, never tappable
--   HUD         CoreUISafeInsets: the plaza's counters, menu rail, Train (hidden in a minigame)
--   Game        CoreUISafeInsets: a minigame's own HUD, in the same scaled box as the HUD, so
--               the plaza HUD can hide for every game at once and the game's UI stays (#1893)
--   Topbar      TopbarSafeInsets: the status row right of Roblox's buttons (#1862)
--   Panels      CoreUISafeInsets: the open menu card, over the HUD
--   FX          CoreUISafeInsets: coin flights and pops, in the HUD's coordinate space
--   Transition  full-bleed, on top: zone wipes and cover / uncover
--
--   local layers = env.layers                       -- built once in init.client.luau
--   frame.Parent = layers.get("FX")
--   local top = layers.topbar()                     -- GuiService.TopbarInset height, live
--
-- Positions stay in Slots.luau (device/Fit); Layers only says which ScreenGui draws where.

local Layers = {}

Layers.ORDER = table.freeze({ "Background", "HUD", "Game", "Topbar", "Panels", "FX", "Transition" })
-- Room between layers for a framework ScreenGui to slot in. The HUD stays at DisplayOrder 0,
-- the default every framework ScreenGui (settings, leaderboard, hints) also uses, so none of
-- those slips under the HUD; Background sits below it.
Layers.DISPLAY_STEP = 10
Layers.FULL_BLEED = table.freeze({ Background = true, Transition = true })
-- Topbar draws inside the Roblox top bar's strip (right of its buttons); children may hang
-- below the 58 px strip and still draw — the race row's toast uses that.
Layers.TOPBAR = table.freeze({ Topbar = true })
-- Panels (Slots.panel): a share of the safe area, capped by a UISizeConstraint so a card never
-- sprawls on a tablet or desktop; its ScrollingFrame scrolls on a short landscape phone.
Layers.PANEL = table.freeze({ scale = 0.92, max = 520 })
Layers.MIN_TOUCH = 44 -- pt: every hit area, even when its art is smaller

export type Env = {
	Instance: any,
	Enum: any,
	guiService: any?, -- GuiService, for TopbarInset; nil in specs without one
	prefix: string?, -- ScreenGui names: `{prefix}{Layer}` (default "Simulator")
	-- #1198: the HUD box (client/ui/Stage), handed out as get("HUD"); each() keeps the guis
	stage: ((gui: any) -> any)?,
}

export type Layers = {
	get: (name: string) -> any,
	each: () -> { any },
	topbar: () -> number,
	mount: (into: any) -> (),
}

function Layers.new(env: Env): Layers
	local Enum = env.Enum -- injected: the real Enum in Roblox, a fake in specs
	local guis = {}
	for i, name in Layers.ORDER do
		local gui = env.Instance.new("ScreenGui")
		gui.Name = (env.prefix or "Simulator") .. name
		gui.ResetOnSpawn = false
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- a raised card keeps its rows on top
		gui.DisplayOrder = (i - 2) * Layers.DISPLAY_STEP -- Background -10, HUD 0, ...
		if Layers.FULL_BLEED[name] then
			gui.ScreenInsets = Enum.ScreenInsets.None -- under the top bar and notch too
		elseif Layers.TOPBAR[name] then
			gui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets -- the top bar itself
		else -- clear of notches, the home bar and the Roblox top bar
			gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		end
		guis[name] = gui
	end

	-- HUD and Game share the Stage box (#1198), so Slots place a game's cards exactly as before.
	local staged = {
		HUD = env.stage and env.stage(guis.HUD),
		Game = env.stage and env.stage(guis.Game),
	}
	local l = {}
	function l.get(name: string): any
		return staged[name] or assert(guis[name], `Layers: no layer {name}`)
	end
	-- Back to front.
	function l.each(): { any }
		local out = {}
		for _, name in Layers.ORDER do
			table.insert(out, guis[name])
		end
		return out
	end
	-- The Roblox top bar's height in pixels, read live (never hard-coded); 0 without GuiService.
	function l.topbar(): number
		local inset = env.guiService and env.guiService.TopbarInset
		return if inset then inset.Height else 0
	end
	function l.mount(into: any)
		for _, gui in l.each() do
			gui.Parent = into
		end
	end
	return table.freeze(l)
end

return table.freeze(Layers)
