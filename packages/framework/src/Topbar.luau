--!strict
-- Topbar (#585): one icon per menu in Roblox's top bar (gamepad-selectable, clear of the
-- notch), each with a notice count fed by Cues: the visible cues that mark that menu. Opening
-- a menu acts on its cues, so its count clears at once. The icons come from TopbarPlus
-- (MPL-2.0, vendor/TopbarPlus, used unmodified); the client passes its Icon module in, so
-- specs run with a fake one.

local Cues = require("./Cues")

export type Menu = {
	id: string, -- the `on` id its cues use
	label: string, -- from the game's string table, never a literal
	image: number?, -- our own icon asset, when the game has one
	open: () -> (),
}

local Topbar = {}

-- Notice count per menu id: how many of the cues Cues would show right now mark it.
function Topbar.counts(state: Cues.State, cues: { Cues.Cue }, menus: { Menu }): { [string]: number }
	local counts = {}
	for _, menu in menus do
		counts[menu.id] = 0
	end
	for _, cue in Cues.visible(state, cues) do
		if counts[cue.on] then
			counts[cue.on] += 1
		end
	end
	return counts
end

-- The player opened `menuId`: every cue marking it is acted on, shown or not.
function Topbar.opened(state: Cues.State, cues: { Cues.Cue }, menuId: string)
	for _, cue in cues do
		if cue.on == menuId then
			Cues.act(state, cue.id)
		end
	end
end

-- Creates the icons. `current()` returns the cues the game offers now; call `sync` after
-- they change. Returns the icons by menu id and `sync`.
function Topbar.mount(
	Icon: any,
	menus: { Menu },
	state: Cues.State,
	current: () -> { Cues.Cue }
): { icons: { [string]: any }, sync: () -> () }
	local icons: { [string]: any } = {}
	local function sync()
		local counts = Topbar.counts(state, current(), menus)
		for id, icon in icons do
			icon:clearNotices()
			for _ = 1, counts[id] do
				-- Cleared only by clearNotices: TopbarPlus would otherwise clear a notice on
				-- deselect, which oneClick fires right after every click.
				icon:notify(icon.endNotices)
			end
		end
	end
	for _, menu in menus do
		local icon = Icon.new()
		icon:setLabel(menu.label)
		if menu.image then
			icon:setImage(menu.image)
		end
		icon:oneClick(true) -- a button, not a toggle: it deselects itself after the click
		icon:bindEvent("selected", function()
			Topbar.opened(state, current(), menu.id)
			menu.open()
			sync()
		end)
		icons[menu.id] = icon
	end
	sync()
	return { icons = icons, sync = sync }
end

return Topbar
