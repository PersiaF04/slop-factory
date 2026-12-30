-- Kite Workshop card (#852 lane F): the parts and kites the server sends on WorkshopSync. Craft
-- sends CraftKite with the best owned part per slot (Workshop.best), in Workshop.SLOTS order;
-- each crafted kite has a Fly button (FlyKite). A Workshop button at the top of the Shop opens
-- it, since the top bar keeps to four menus (#722).
-- Moved out of init.client.luau (#1756 split): init mounts it with env.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Simulator.Config)
local Panels = require(ReplicatedStorage.Framework.Panels)
local Rules = require(ReplicatedStorage.Simulator.Rules)
local Workshop = require(ReplicatedStorage.Simulator.Workshop)

local WorkshopView = {}

function WorkshopView.mount(env: any)
	if not Config.workshop then
		return
	end
	local remotes, roots, shop, HUE = env.remotes, env.roots, env.shopBody, env.hue
	local list, section, heading, infoRow = env.list, env.section, env.heading, env.infoRow
	local paint, button = env.paint, env.button
	local text = Rules.WORKSHOP_TEXT
	local card, body = list(text.title, HUE.shop)
	roots.workshop = card
	button(text.title, env.shop.add(section(shop, 0), "workshop", 0), function()
		Panels.toggle(roots, "workshop")
	end, HUE.goals)
	local craftRemote = remotes:WaitForChild("CraftKite") :: RemoteEvent
	local flyRemote = remotes:WaitForChild("FlyKite") :: RemoteEvent
	local pick: { [string]: string }? = nil
	local craft = button("", section(body, 1), function()
		if pick then
			local ids = {}
			for i, slot in Workshop.SLOTS do
				ids[i] = pick[slot]
			end
			craftRemote:FireServer(table.unpack(ids))
		end
	end, HUE.goals)
	local rows = section(body, 2)
	local function render(synced: any)
		local owned = synced.parts or {}
		local bonus, missing
		pick, bonus, missing = Workshop.best(Config.workshop, owned)
		craft.Text = if pick
			then string.format(text.craft, math.round(bonus * 100))
			else string.format(text.need, missing)
		paint(craft, if pick then HUE.goals else HUE.locked)
		for _, child in rows:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		heading(rows, 1, text.kites)
		for i, kite in synced.kites or {} do
			local line = string.format(text.kite, i, math.round(kite.bonus * 100))
			infoRow(rows, 2 * i, text.icons.kite, line, HUE.shop)
			local label = if kite.flown then text.flying else text.fly
			local hue = if kite.flown then HUE.locked else HUE.zone
			local fly = button(string.format(label, i), rows, function()
				flyRemote:FireServer(i)
			end, hue)
			local wrap = fly.Parent :: Frame
			wrap.LayoutOrder = 2 * i + 1
		end
		heading(rows, 1000, text.parts)
		local parts = Workshop.owned(Config.workshop, owned)
		for i, row in parts do
			local fmt = if row.shiny then text.shiny else text.part
			local icon = if row.shiny then text.icons.shiny else text.icons.part
			local line = string.format(fmt, row.part.name, row.part.slot, row.count)
			infoRow(rows, 1000 + i, icon, line, HUE.pets)
		end
		if #parts == 0 then
			heading(rows, 1001, text.empty)
		end
	end
	local workshopSync = remotes:WaitForChild("WorkshopSync") :: RemoteEvent
	workshopSync.OnClientEvent:Connect(render)
	render({})
end

return WorkshopView
