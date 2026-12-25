local AvatarFx = require("../packages/framework/src/AvatarFx")
local Config = require("../templates/fighter/src/shared/Config")

return function(t)
	t.test("aura shapes differ, unknown names fall back to ember", function()
		local ember, storm, halo =
			AvatarFx.shape("ember"), AvatarFx.shape("storm"), AvatarFx.shape("halo")
		t.expect(ember.rise > storm.rise and storm.spread > ember.spread and halo.size > ember.size)
		t.expect(AvatarFx.shape("nope") == ember and AvatarFx.shape(nil) == ember)
		for _, tier in Config.transformation.tiers do
			t.expect(AvatarFx.SHAPES[tier.aura], `{tier.id}: unknown aura {tier.aura}`)
		end
	end)

	t.test("the charge-up shake builds to its strength and stops at the burst", function()
		local function peak(from: number, to: number, strength: number): number
			local most = 0
			for t10 = from * 100, to * 100 do
				local x, y = AvatarFx.shake(t10 / 100, 2, strength)
				most = math.max(most, math.abs(x), math.abs(y))
			end
			return most
		end
		t.expect(peak(0, 0.4, 0.3) < peak(1.6, 1.99, 0.3), "builds up")
		t.expect(peak(0, 2, 0.3) <= 0.3 and peak(0, 2, 0) == 0)
		local x, y = AvatarFx.shake(2, 2, 0.3)
		t.expect(x == 0 and y == 0, "no shake once the form bursts out")
	end)
end
