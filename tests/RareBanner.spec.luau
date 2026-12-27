-- RareBanner (#1186): the rare-pull banner's paper ticket, built under the Lune roblox fake.
local roblox = require("@lune/roblox")
local RareBanner = require("../templates/simulator/src/client/ui/RareBanner")
local PullBanner = require("../templates/simulator/src/shared/PullBanner")
local Theme = require("../templates/simulator/src/shared/Theme")
local RewardFx = require("../packages/framework/src/RewardFx")

local RARITIES = { { name = "Common" }, { name = "Rare" }, { name = "Legendary" } }
local function rig(lease: any?) -- a ticket whose fx.lease("viewport") hands out `lease`
	local released, placed, models = {}, 0, roblox.Instance.new("Folder")
	local moth = roblox.Instance.new("Part")
	moth.Name, moth.Parent = "gale_moth", models
	local fx = {
		lease = function()
			return lease
		end,
		release = function(i)
			table.insert(released, i)
		end,
	} -- stylua: ignore
	local place = function()
		placed += 1
	end
	local env = { rbx = roblox, fx = fx, theme = Theme, rule = PullBanner, place = place }
	env.layer, env.rarities, env.colour =
		roblox.Instance.new("ScreenGui"), RARITIES, RewardFx.rarityColour
	env.models, env.phone = models, true
	return RareBanner.ticket(env :: any), released, placed
end
local function pull(rarity: string, id: string?): any
	return { player = "Ava", item = "Gale Moth", rarity = rarity, id = id, count = 2, rank = 0 }
end

return function(t)
	t.test("placed once and hidden; paints who, what and the rarity colour", function()
		local ticket, _, placed = rig(nil)
		t.expect(placed == 1 and ticket.card.Visible == false and not ticket.paint(pull("Rare")))
		local texts = {}
		for _, label in ticket.frame:GetDescendants() do
			if label:IsA("TextLabel") then
				t.expect(not label.TextScaled and label.TextSize >= 14, "fixed text, 14+ on phones")
				texts[label.Text] = true
			end
		end
		t.expect(texts["Ava pulled"] and texts["Rare Gale Moth x2"], "both lines")
		local tint = roblox.Color3.fromHex(RewardFx.rarityColour(RARITIES, "Rare"))
		t.expect(ticket.stub.BackgroundColor3 == tint, "the stub wears the rarity colour")
		t.expect(ticket.paint(pull("Legendary")), "the rarest tier is loud")
		t.expect(ticket.card:FindFirstChildOfClass("UIStroke").Thickness == Theme.stroke.bold)
	end)

	t.test("the model borrows the pooled viewport; the cut-paper seal covers otherwise", function()
		local view = roblox.Instance.new("ViewportFrame")
		local ticket, released = rig(view)
		local seal = ticket.stub:FindFirstChild("Seal")
		ticket.paint(pull("Rare", "gale_moth"))
		t.expect(view.Parent == ticket.stub and view:FindFirstChildOfClass("Camera") ~= nil)
		t.expect(view:FindFirstChildOfClass("WorldModel") and not seal.Visible, "model, no seal")
		ticket.drop()
		t.expect(released[1] == view and #view:GetChildren() == 0, "cleared and given back")
		ticket.paint(pull("Rare", "no_such_critter"))
		t.expect(seal.Visible and #released == 1, "no model: the seal, no lease")
		local busy = rig(nil)
		busy.paint(pull("Rare", "gale_moth"))
		t.expect(busy.stub:FindFirstChild("Seal").Visible, "pool busy: the seal")
	end)
end
