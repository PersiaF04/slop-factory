local Receipts = require("../packages/framework/src/Receipts")

local PRODUCTS = { [101] = { coins = 100 } }

local function setup(overrides)
	local world = { players = { [1] = { coins = 0 } }, grants = 0 }
	local options = {
		products = PRODUCTS,
		getData = function(userId)
			return world.players[userId]
		end,
		grant = function(_, data, product)
			world.grants += 1
			data.coins += product.coins
			return true
		end,
	}
	for key, value in overrides or {} do
		options[key] = value
	end
	return Receipts.new(options), world
end

local function receipt(id, product)
	return { PurchaseId = id, PlayerId = 1, ProductId = product or 101 }
end

return function(t)
	t.test("duplicate receipts grant once", function()
		local process, world = setup()
		t.expect(process(receipt("a")) == "PurchaseGranted")
		t.expect(process(receipt("a")) == "PurchaseGranted")
		t.expect(world.grants == 1 and world.players[1].coins == 100)
	end)

	t.test("unknown product or absent player is retried later", function()
		local process, world = setup()
		t.expect(process(receipt("b", 999)) == "NotProcessedYet")
		local data = world.players[1]
		world.players[1] = nil
		t.expect(process(receipt("c")) == "NotProcessedYet")
		world.players[1] = data
		t.expect(process(receipt("c")) == "PurchaseGranted" and world.grants == 1)
	end)

	t.test("player leaving mid-grant: retry after rejoin does not grant again", function()
		local saved = true
		local process, world = setup({
			confirmSaved = function()
				return saved
			end,
		})
		saved = false -- left before the save was confirmed; the session end saved the data anyway
		t.expect(process(receipt("d")) == "NotProcessedYet")
		saved = true
		t.expect(process(receipt("d")) == "PurchaseGranted")
		t.expect(world.grants == 1 and world.players[1].coins == 100)
	end)

	t.test("a receipt delivered again while the first is still saving is retried", function()
		local process, nested
		process = setup({
			confirmSaved = function()
				nested = process(receipt("e"))
				return true
			end,
		})
		t.expect(process(receipt("e")) == "PurchaseGranted" and nested == "NotProcessedYet")
	end)

	t.test("a failing grant is retried and history is bounded", function()
		local fail = true
		local process, world = setup({
			grant = function(_, data)
				if fail then
					error("boom")
				end
				data.coins += 1
				return true
			end,
			historySize = 3,
		})
		t.expect(process(receipt("f")) == "NotProcessedYet")
		fail = false
		for _, id in { "f", "g", "h", "i" } do
			t.expect(process(receipt(id)) == "PurchaseGranted")
		end
		local history = world.players[1]._purchases
		t.expect(#history == 3 and history[1] == "g" and world.players[1].coins == 4)
	end)
end
