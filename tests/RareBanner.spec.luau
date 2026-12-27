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
	return RareBanner.ticket(env :: any), released, placed, env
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

	t.test(
		"new() shows one banner at a time, rarer first, and holds each its rarity's time",
		function()
			local _, released, _, env = rig(roblox.Instance.new("ViewportFrame"))
			local holds, pulses = {}, 0
			env.delay = function(seconds, fn)
				table.insert(holds, { seconds = seconds, fn = fn })
			end
			env.motion = { -- gated, as Motion is under reduced motion: the goal at once, no tween
				tween = function(inst, _, goal)
					for k, v in goal do
						inst[k] = v
					end
					return nil
				end,
				scale = function()
					pulses += 1
				end,
			}
			local banner = RareBanner.new(env)
			local card = banner.frame:FindFirstChild("Card")
			local function shown(): string?
				for _, label in card:GetDescendants() do
					if label:IsA("TextLabel") and label.LayoutOrder == 2 then
						return if card.Visible then label.Text else nil
					end
				end
				return nil
			end
			banner.push({ player = "Ava", item = "Gale Moth", rarity = "Rare", id = "gale_moth" })
			banner.push({ player = "Bo", item = "Puff", rarity = "Common" }) -- never a banner
			banner.push({ player = "Cy", item = "Puff", rarity = "Rare" })
			banner.push({ player = "Di", item = "Drake", rarity = "Legendary" })
			t.expect(shown() == "Rare Gale Moth" and card.AnchorPoint == roblox.Vector2.new(0, 0))
			t.expect(
				#holds == 1 and holds[1].seconds == PullBanner.hold(RARITIES, "Rare"),
				"one hold"
			)
			holds[1].fn()
			t.expect(
				shown() == "Legendary Drake" and #released == 1,
				"the rarer waiting one is next"
			)
			t.expect(pulses == 1 + 2, "the stub pulses; the loud tier pulses the card too")
			holds[2].fn()
			t.expect(shown() == "Rare Puff", "then the rest, in order")
			holds[3].fn()
			t.expect(shown() == nil and #holds == 3, "then hidden until the next pull")
		end
	)
end
