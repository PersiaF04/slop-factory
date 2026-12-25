local RewardLayer = require("../packages/framework/src/RewardLayer")
local Accessibility = require("../packages/framework/src/Accessibility")

return function(t)
	local rare = { name = "Ember Crown", rarity = "Legendary", color = "#ffd43b", rare = true }
	local common = { name = "Copper Coin", rarity = "Common", color = "#b08d57", rare = false }

	t.test("a counter rolls toward its value and never jumps", function()
		local shown = RewardLayer.roll(0, 1000, 0.1)
		t.expect(shown > 0 and shown < 1000, `shown {shown} should trail the jump`)
		for _ = 1, 40 do
			shown = RewardLayer.roll(shown, 1000, 0.1)
		end
		t.expect(shown == 1000, `shown {shown} should settle on the value`)
	end)

	t.test("a gain flies to its counter with short text", function()
		local fly = RewardLayer.fly(1200)
		t.expect(fly.text == "+1.2K" and fly.seconds > 0)
		t.expect(RewardLayer.fly(-30).text == "-30")
	end)

	t.test("reveal cards carry the rarity colour; rares get the slow-mo build", function()
		local card = RewardLayer.card(rare)
		t.expect(card.color == "#ffd43b" and card.text == "Ember Crown (Legendary)")
		t.expect(card.slowmo == RewardLayer.SLOWMO_SECONDS and card.particles == 40)
		t.expect(RewardLayer.card(common).slowmo == 0, "common pulls reveal at full speed")
	end)

	t.test("reduced motion drops the slow-mo; low end drops the particles", function()
		local calm = Accessibility.defaults()
		calm.reducedMotion = true
		t.expect(RewardLayer.card(rare, calm).slowmo == 0)
		t.expect(RewardLayer.card(rare, nil, true).particles == 6)
	end)

	t.test("toasts fire only for other players' rare pulls", function()
		t.expect(RewardLayer.toast("Sam", rare) == "Sam pulled a rare Ember Crown!")
		t.expect(RewardLayer.toast("Sam", common) == nil)
	end)
end
