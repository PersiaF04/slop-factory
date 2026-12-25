local Models = require("../packages/framework/src/Models")

local function asset(name: string)
	return {
		name = name,
		Clone = function(self)
			return { name = self.name, clone = true }
		end,
	}
end

return function(t)
	t.test("models come from Config.art and fall back to the placeholder", function()
		local config = { art = { slug = 77, frost_fern = 0, broken = 99 } }
		local loads = 0
		local models = Models.new(config, function(assetId)
			loads += 1
			if assetId == 99 then
				error("asset not available")
			end
			return asset(`asset {assetId}`)
		end)
		local function placeholder()
			return { name = "block" }
		end
		local model, real = models.make("slug", placeholder)
		t.expect(real and model.name == "asset 77" and model.clone, "a clone of the asset")
		t.expect(models.make("slug", placeholder).name == "asset 77" and loads == 1, "loaded once")
		t.expect(not select(2, models.make("frost_fern", placeholder)), "id 0 means no art yet")
		t.expect(models.make("ghost", placeholder).name == "block", "no id")
		t.expect(models.make("broken", placeholder).name == "block" and loads == 2, "load failed")
		models.make("broken", placeholder)
		t.expect(loads == 2, "a failed load is not retried every spawn")
		t.expect(Models.assetId({}, "slug") == nil, "a game without art")
	end)
end
