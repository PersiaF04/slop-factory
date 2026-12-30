-- Playtime gifts (#888): the spec's `playtime` grid, a session's clock and one claim per slot,
-- and the gift-only `exclusive` critter that no egg, ring or set holds.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Collectibles = require("../packages/framework/src/Collectibles")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/simulator/src/shared/Rules")
local SkyRings = require("../templates/simulator/src/shared/SkyRings")
local Spec = require("../tools/factory/spec")

local TEXT = fs.readFile("games/kite-rush/spec.yaml")
local function loadSpec(edit: ((any) -> ())?): (any, { string }?)
	local spec = serde.decode("yaml", TEXT)
	if edit then
		edit(spec)
	end
	return Spec.parse(serde.encode("yaml", spec), "simulator")
end

return function(t)
	t.test("kite-rush: 12 slots from 2 to 30 minutes, the last an exclusive critter", function()
		local gifts = Rules.gifts(loadSpec())
		t.expect(#gifts == 12 and gifts[1].at == 2 and gifts[12].at == 30, "the grid")
		local at = {}
		for _, gift in gifts do
			at[gift.at] = true
		end
		for _, anchor in { 2, 5, 10, 15, 20, 25, 30 } do -- the epic's named unlocks
			t.expect(at[anchor] == true, `a slot opens at {anchor} minutes`)
		end
		t.expect(gifts[12].reward.pet == "giftwrap_gecko", "the 30-minute critter")
	end)

	t.test("a slot opens on the session clock and claims once", function()
		local config = loadSpec()
		local session = Rules.giftSession(1000)
		t.expect(Rules.giftLeft(config, session, 1, 1000) == 120, "2 minutes to the first")
		t.expect(Rules.claimGift(config, session, 1, 1100) == nil, "not open yet")
		t.expect(Rules.claimGift(config, session, 1, 1120).trains == 100, "open at 2 minutes")
		t.expect(Rules.claimGift(config, session, 1, 1130) == nil, "once a session")
		t.expect(Rules.giftLeft(config, session, 13, 1130) == nil, "no thirteenth slot")
		t.expect(Rules.claimGift(config, session, 13, 9999) == nil)
		local fresh = Rules.giftSession(5000)
		t.expect(Rules.giftLeft(config, fresh, 12, 5000) == 1800, "a new session starts over")
	end)

	t.test("the gift critter is in no egg, no ring drop and no set", function()
		local config = loadSpec()
		for _, egg in Rules.eggs(config) do
			for _, item in Rules.eggPool(config, egg.id).collectibles do
				t.expect(item.id ~= "giftwrap_gecko", `{egg.id} hatches the gift`)
			end
		end
		for pick = 0, 0.99, 0.11 do
			t.expect(SkyRings.critter(config, "meadow", pick) ~= "giftwrap_gecko", "rings")
		end
		for _, set in Rules.sets(config) do
			for _, item in set.items do
				t.expect(item.id ~= "giftwrap_gecko", `{set.name} set needs the gift`)
			end
		end
	end)

	t.test("each gift pays one complete reward in a spec currency", function()
		for _, bad in
			{
				{},
				{ currency = "Gems" },
				{ boost = "luck" },
				{ trains = 5, spin = 1 },
				{ currency = "Bananas", amount = 3 },
			}
		do
			local _, errors = loadSpec(function(spec)
				spec.playtime.gifts[1].reward = bad
			end)
			t.expect(
				table.concat(errors or {}, ","):find("gifts[1].reward", 1, true) ~= nil,
				serde.encode("json", bad)
			)
		end
	end)

	t.test("streak day 7 gives the Mythic kite once a save (#888)", function()
		local config, data = loadSpec(), {}
		t.expect(config.streakGift.day == 7, "on day 7")
		t.expect(Rules.pet(config, config.streakGift.pet).rarity == "Mythic", "a Mythic")
		t.expect(Rules.streakGift(config, data, 6) == nil, "not before")
		t.expect(Rules.streakGift(config, data, 7) == "sunday_sunkite", "day 7")
		t.expect(Rules.streakGift(config, data, 8) == nil, "once a save")
		t.expect(
			Rules.streakGift(config, {}, 9) == "sunday_sunkite",
			"a late streak still earns it"
		)
		local _, errors = loadSpec(function(spec)
			spec.streakGift.pet = "thunder_ray"
		end)
		t.expect(
			table.concat(errors or {}, ","):find("streakGift.pet", 1, true) ~= nil,
			"exclusive"
		)
	end)

	t.test("the day-7 grant lands in the inventory, or waits for room", function()
		local config = loadSpec()
		local inventory = Inventory.new({
			collection = Collectibles.new(config.collection),
			capacity = 1,
			slots = 1,
		})
		local data = Rules.defaults(config)
		inventory:add(data, "puff_sprite")
		t.expect(Rules.grantStreakGift(config, inventory, data, 7) == nil, "full: nothing lands")
		t.expect(data.streakGift == nil, "unmarked for the next claim")
		data.inventory = {}
		t.expect(Rules.grantStreakGift(config, inventory, data, 8) == "sunday_sunkite", "lands")
		t.expect(inventory:count(data) == 1 and data.streakGift, "held and marked")
		t.expect(Rules.grantStreakGift(config, inventory, data, 9) == nil, "once a save")
	end)

	t.test("slots must rise and a pet gift must be exclusive", function()
		local _, errors = loadSpec(function(spec)
			spec.playtime.gifts[2].at = 1
			spec.playtime.gifts[3].reward = { pet = "puff_sprite" }
		end)
		local text = table.concat(errors or {}, ",")
		t.expect(text:find("gifts[2].at", 1, true) ~= nil, "a slot before the last")
		t.expect(text:find("gifts[3].reward.pet", 1, true) ~= nil, "an egg critter")
		t.expect(#Rules.gifts(loadSpec(function(spec)
			spec.playtime = nil
		end)) == 0, "no block, no grid")
	end)
end
