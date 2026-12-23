local SaveSchema = require("../packages/framework/src/SaveSchema")

local function schemaV2()
	return SaveSchema.new({
		version = 2,
		defaults = { coins = 0, gems = 0, settings = { music = true, sfx = true }, pets = {} },
		migrations = {
			-- v1 stored a single "money" field; v2 renames it to coins.
			[1] = function(data)
				data.coins, data.money = data.money or 0, nil
				return data
			end,
		},
	})
end

return function(t)
	t.test("fresh saves are deep copies of the defaults", function()
		local schema = schemaV2()
		local a, b = schema:fresh(), schema:fresh()
		a.settings.music = false
		t.expect(a._version == 2 and b.settings.music == true and schema.defaults.settings.music)
	end)

	t.test("migrates v1 to v2 and reconciles new fields", function()
		local data = schemaV2():load({ money = 120, settings = { music = false } })
		t.expect(data ~= nil and data._version == 2)
		t.expect(data.coins == 120 and data.money == nil, "renamed money -> coins")
		t.expect(data.gems == 0 and data.settings.sfx == true, "missing keys filled")
		t.expect(data.settings.music == false, "existing values kept")
	end)

	t.test("current saves load unchanged", function()
		local data =
			schemaV2():load({ _version = 2, coins = 5, gems = 1, settings = {}, pets = { "a" } })
		t.expect(data ~= nil and data.coins == 5 and data.pets[1] == "a")
	end)

	t.test("refuses saves from a newer version", function()
		local data, reason = schemaV2():load({ _version = 3, coins = 1 })
		t.expect(data == nil and reason ~= nil)
	end)

	t.test("every older version needs a migration", function()
		t.expect(
			not pcall(SaveSchema.new, { version = 3, defaults = {}, migrations = { [1] = print } })
		)
	end)
end
