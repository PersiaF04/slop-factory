local Sounds = require("../packages/framework/src/Sounds")

local function registry(): Sounds.Registry
	local r = {}
	for _, name in Sounds.SLOTS do
		r[name] = { source = "original", prompt = `generated {name}` }
	end
	for _, name in Sounds.MEME do
		r[name] = { source = "original", prompt = `generated {name}` }
	end
	return r
end

return function(t)
	t.test("a full registry of prompted originals validates", function()
		t.expect(#Sounds.validate(registry()) == 0)
	end)

	t.test("missing slots and missing provenance are errors", function()
		local r = registry()
		r.coin = nil :: any
		r.upgrade = { source = "original" }
		r.badge = { source = "creator-store-public", assetId = "123" }
		local errors = Sounds.validate(r)
		t.expect(#errors == 3, `expected 3 errors, got {#errors}`)
	end)

	t.test("an unknown source can never pass as creator store", function()
		local r = registry()
		r.click = { source = "uploaded", assetId = "rbxassetid://9" } :: any
		r.coin = { source = "creator_store_public", assetId = "rbxassetid://2" } :: any
		local errors = Sounds.validate(r)
		t.expect(#errors == 2, `expected 2 errors, got {#errors}`)
	end)

	t.test("creator store slots are welcome with ids and creators", function()
		local r = registry()
		r.click = { source = "creator-store-roblox", assetId = "rbxassetid://1" }
		r.coin =
			{ source = "creator-store-public", assetId = "rbxassetid://2", creator = "soundSmith" }
		t.expect(#Sounds.validate(r) == 0)
	end)

	t.test("meme slots are required, prompted originals like the rest", function()
		local r = registry()
		r.bassBoom = nil :: any
		r.bruh = { source = "original" }
		t.expect(#Sounds.validate(r) == 2)
	end)

	t.test("promo exports only ever take originals", function()
		local r = registry()
		r.click = { source = "creator-store-roblox", assetId = "rbxassetid://1" }
		local out = Sounds.forExport(r)
		t.expect(out.click == nil and out.coin ~= nil)
	end)

	t.test("removed creator ids get flagged for fallback", function()
		local r = registry()
		r.click = { source = "creator-store-roblox", assetId = "dead-beef" }
		r.coin = { source = "creator-store-public", assetId = "still-live", creator = "s" }
		r.upgrade = { source = "original", prompt = "p", assetId = "dead-beef" }
		local flagged = Sounds.flagRemoved(r, { ["dead-beef"] = true })
		t.expect(#flagged == 1 and flagged[1] == "click", "originals are left alone")
	end)

	t.test("every UI kit event fires a real slot", function()
		local known = {}
		for _, name in Sounds.SLOTS do
			known[name] = true
		end
		for _, name in Sounds.MEME do
			known[name] = true
		end
		for _, slot in Sounds.KIT_EVENTS do
			t.expect(known[slot] == true, `kit event maps to unknown slot {slot}`)
		end
	end)

	t.test("the slider scales a bus and zero is a true mute", function()
		t.expect(Sounds.level("ui", 1) == Sounds.VOLUME.ui)
		t.expect(Sounds.level("ui", 0) == 0)
		t.expect(Sounds.level("nope", 1) == Sounds.VOLUME.master)
		t.expect(Sounds.level("duck", 1) == Sounds.VOLUME.duck)
		t.expect(Sounds.level("ui", 2) == Sounds.VOLUME.ui, "clamped above 1")
	end)
end
