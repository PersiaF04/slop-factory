local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Distinct = require("../tools/factory/distinct")
local Draft = require("../tools/factory/ideas/draft")
local Spec = require("../tools/factory/spec")

local HOOK = "Wild creatures copy your emotes and tame when you mirror theirs back"

local function base(slug: string): any
	return serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`))
end

return function(t)
	t.test("the same hook drafts the same spec", function()
		local a, b =
			Draft.make(base("tame-a-glimmer"), HOOK), Draft.make(base("tame-a-glimmer"), HOOK)
		t.expect(serde.encode("json", a) == serde.encode("json", b))
		t.expect(a.uniqueMechanic == HOOK and string.match(a.slug, "^[a-z]+%-[a-z]+$"), a.slug)
	end)

	-- An obby has no named items or loop numbers to vary, so its drafts stay too close to the base
	-- and the gate holds them back; the ideas command reports that instead of writing them.
	t.test("drafts of every game validate; all but obby pass the distinctness gate", function()
		for _, slug in fs.readDir("games") do
			if not fs.isFile(`games/{slug}/spec.yaml`) then
				continue -- e.g. games/_drafts
			end
			local text = fs.readFile(`games/{slug}/spec.yaml`)
			local template = string.match(text, "\ntemplate:%s*([%w_]+)")
			local draft = Draft.make(serde.decode("yaml", text), `{HOOK} in {slug}`)
			local parsed, errors = Spec.parse(serde.encode("yaml", draft), template)
			t.expect(parsed, `{slug}: {table.concat(errors, "; ")}`)
			local score = Distinct.score(draft, base(slug))
			t.expect(
				(score < Distinct.LIMIT) == (template ~= "obby"),
				`{slug}: {score} like its base`
			)
		end
	end)

	t.test("names are invented, ids and rarities kept for the loop's references", function()
		local original, draft = base("tame-a-glimmer"), Draft.make(base("tame-a-glimmer"), HOOK)
		t.expect(draft.name ~= original.name and draft.theme.primary ~= original.theme.primary)
		local first, copy = original.collection.collectibles[1], draft.collection.collectibles[1]
		t.expect(copy.id == first.id and copy.rarity == first.rarity and copy.name ~= first.name)
		t.expect(draft.monetization.products[1].id == original.monetization.products[1].id)
	end)
end
