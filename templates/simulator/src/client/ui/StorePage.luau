--!strict
-- StorePage (#1184): the Robux store page inside the Perks card's list. The hero banner on
-- top (the best unowned pass, swapped as passes are bought, gone once all are owned), then
-- each Store shelf: a heading and its StoreCards. A tap opens Roblox's own prompt only when
-- Store.canPrompt says so; the server grants every purchase. Built once; no per-frame work.
--
--   local page = StorePage.mount(env, { list = perksList, prompt = prompt, on = connect })
--   page.setOwned(passId, true)            -- after an ownership check
--   page.refresh(eventOn, raidOn)          -- event / raid-only products follow their window

local StoreCard = require("./StoreCard")

local StorePage = {}

export type Env = StoreCard.Env & {
	config: any, -- the game's Config
	emblems: any, -- ReplicatedStorage.Simulator.Emblems
	shows: (config: any, item: any, eventOn: boolean, raidOn: boolean) -> boolean, -- Rules.shopShows
}

-- o.on(button, "Activated", fn) connects a signal (the client passes a Connect wrapper).
function StorePage.mount(env: Env, o: { list: any, prompt: (entry: any) -> (), on: any }): any
	local Store, rbx = env.store, env.rbx
	local UDim2 = rbx.UDim2 -- device-check: ignore (the gate reads literal `UDim2.` after `=`)
	local page = { owned = {} :: { [number]: boolean }, count = 0 }
	local function add(node: any)
		page.count += 1
		node.LayoutOrder, node.Parent = page.count, o.list
	end
	function page.buy(e: any)
		if Store.canPrompt(e, page.owned[e.id]) then
			o.prompt(e)
		end
	end

	local holder = rbx.Instance.new("Frame")
	holder.Name, holder.BackgroundTransparency = "StoreHero", 1
	holder.Size = UDim2.new(1, 0, 0, StoreCard.HERO)
	add(holder)
	local shelves = {}
	for _, shelf in Store.shelves(env.config) do
		local entry = { heading = StoreCard.heading(env, shelf.title), cards = {} }
		add(entry.heading)
		for _, e in shelf.entries do
			local card = StoreCard.row(env, e, env.emblems[e.emblem])
			o.on(card.buy, "Activated", function()
				page.buy(e)
			end)
			add(card.frame)
			table.insert(entry.cards, { card = card, e = e })
		end
		table.insert(shelves, entry)
	end

	-- One Best Value ribbon (#1756): Store.bestValue's pick wears it, inside the card.
	local best = Store.bestValue(env.config)
	if best then
		for _, shelf in shelves do
			for _, c in shelf.cards do
				if c.e.key == best.key then
					StoreCard.ribbon(env, c.card.frame)
				end
			end
		end
	end

	local hero: any = nil
	local function paintHero()
		local e = Store.hero(env.config, page.owned)
		if hero and e and hero.e.id == e.id then
			return
		elseif hero then
			hero.card.frame:Destroy()
		end
		holder.Visible = e ~= nil
		hero = e and { e = e, card = StoreCard.hero(env, e, env.emblems[e.emblem]) }
		if hero then
			hero.card.frame.Parent = holder
			o.on(hero.card.buy, "Activated", function()
				page.buy(e)
			end)
			env.motion.open(hero.card.frame)
		end
	end
	paintHero()

	function page.setOwned(id: number, owns: boolean)
		page.owned[id] = owns
		for _, shelf in shelves do
			for _, c in shelf.cards do
				if c.e.id == id then
					c.card.set(owns)
				end
			end
		end
		paintHero()
	end

	-- Products sold only during an event or a raid show in that window; a heading hides with
	-- its last visible card.
	function page.refresh(eventOn: boolean, raidOn: boolean)
		for _, shelf in shelves do
			local any = false
			for _, c in shelf.cards do
				c.card.frame.Visible = env.shows(env.config, c.e.item, eventOn, raidOn)
				any = any or c.card.frame.Visible
			end
			shelf.heading.Visible = any
		end
	end
	page.refresh(false, false)
	return page
end

return table.freeze(StorePage)
