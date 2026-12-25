local StatusScreens = require("../packages/framework/src/StatusScreens")

return function(t)
	local sets = {
		{
			name = "Ember Set",
			bonus = "+10% coins",
			items = {
				{ id = "fox", name = "Ember Fox", rarity = "Common" },
				{ id = "crown", name = "Ember Crown", rarity = "Legendary" },
			},
		},
		{ name = "Empty Set", items = {} },
	}

	t.test("the index silhouettes unowned items and scores each set", function()
		local rows = StatusScreens.index(sets, { fox = true })
		t.expect(rows[1].count == "1/2" and rows[1].percent == 50 and rows[1].bonus == "+10% coins")
		t.expect(rows[1].entries[1].text == "Ember Fox" and not rows[1].entries[1].silhouette)
		t.expect(rows[1].entries[2].text == "???" and rows[1].entries[2].silhouette)
		t.expect(rows[1].entries[2].rarity == "Legendary", "the silhouette still teases the rarity")
		t.expect(rows[2].percent == 100, "an empty set shows complete, not a divide-by-zero")
	end)

	t.test("the profile card carries rank, rarest items and an earned title", function()
		local card = StatusScreens.profile({
			name = "Sam",
			rank = "Gold II",
			title = "Fox Whisperer",
			rarest = { sets[1].items[2] },
		})
		t.expect(card.rank == "Rank Gold II" and card.title == '"Fox Whisperer"')
		t.expect(card.rarest[1] == "Ember Crown (Legendary)")
		t.expect(StatusScreens.profile({ name = "Jo", rank = "Bronze I" }).title == nil)
	end)

	t.test("the board pins your rank and the gap to the next one", function()
		local entries = {
			{ name = "Rex", score = 500 },
			{ name = "Sam", score = 320 },
			{ name = "Jo", score = 100 },
		}
		local board = StatusScreens.board(entries, { name = "Sam", score = 320 })
		t.expect(#board.rows == 3 and board.me.rank == 2 and board.me.gap == "180 to go")
		local top = StatusScreens.board(entries, { name = "Rex", score = 500 })
		t.expect(top.me.gap == StatusScreens.TEXT.top, "rank 1 has no one above")
		local off = StatusScreens.board(entries, { name = "New", score = 0 })
		t.expect(
			off.me.rank == nil and off.me.gap == "101 to the board",
			"your row shows even off the board"
		)
	end)
end
