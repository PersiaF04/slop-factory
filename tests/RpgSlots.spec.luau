-- Rpg HUD slots (#735): every slot fits each Fit screen with its text unclipped, and no two
-- slots overlap, measured or not, except a group's, which the client shows one at a time.
-- Tap slots are laid out at the client's minimum button size (56x44, UISizeConstraint) on
-- touch screens, so a landscape phone's 44 pt floor can't push one button into another.
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local Config = require("../templates/rpg/src/shared/Config")
local Hud = require("../templates/rpg/src/shared/Hud")
local Slots = require("../templates/rpg/src/shared/Slots")
local GoalRail = require("../packages/framework/src/GoalRail")

return function(t)
	t.test("slots fit every screen and stacks match the HUD", function()
		local findings = Fit.audit(Slots :: any)
		t.expect(#findings == 0, table.concat(findings, "; "))
		t.expect(Slots.goals.count == GoalRail.MAX_SLOTS, "one rail slot per GoalRail slot")
		t.expect(Slots.ability.tap, "the ability is a tap target")
	end)

	t.test("no two slots overlap on any screen, groups apart", function()
		for _, screenName in Fit.ORDER do
			local screen = Fit.SCREENS[screenName]
			local area = Layout.safeArea(screen.viewport, screen.topLeft, screen.bottomRight)
			local placed = {}
			for name, slot in Slots :: any do
				for i = 1, slot.count or 1 do
					local rect = Fit.rect(slot, area, i)
					if slot.tap and screen.touch then -- grown from its top-left anchor
						rect.width, rect.height =
							math.max(rect.width, 56), math.max(rect.height, 44)
					end
					local inside = rect.x + rect.width <= area.x + area.width + 0.5
						and rect.y + rect.height <= area.y + area.height + 0.5
					t.expect(inside, `{screenName}: {name}[{i}] leaves the safe area`)
					table.insert(placed, { label = `{name}[{i}]`, slot = slot, rect = rect })
				end
			end
			for a = 1, #placed do
				for b = a + 1, #placed do
					local p, q = placed[a], placed[b]
					local w = math.min(p.rect.x + p.rect.width, q.rect.x + q.rect.width)
						- math.max(p.rect.x, q.rect.x)
					local h = math.min(p.rect.y + p.rect.height, q.rect.y + q.rect.height)
						- math.max(p.rect.y, q.rect.y)
					local grouped = p.slot.group ~= nil and p.slot.group == q.slot.group
					t.expect(
						grouped or w <= 0.5 or h <= 0.5,
						`{screenName}: {p.label} overlaps {q.label}`
					)
				end
			end
		end
	end)

	t.test("every goal rail line fits its slot, for the template and each rpg game", function()
		local configs = { Config }
		for _, slug in fs.readDir("games") do
			local spec = `games/{slug}/spec.yaml`
			if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "rpg" then
				table.insert(configs, luau.load(fs.readFile(`games/{slug}/Config.luau`))())
			end
		end
		local big, width = 99999, Slots.goals.text[1]
		for _, config in configs do
			local max = config.xp.maxLevel
			local goals: { any } = {
				{ kind = "level", level = max, have = big, need = big },
				{ kind = "maxLevel", have = max, need = max },
				{ kind = "renown", rank = 99, have = big, need = big },
			}
			for _, quest in config.quests do
				for _, kind in { "take", "turnIn", "quest" } do
					table.insert(goals, { kind = kind, name = quest.name, have = 99, need = 99 })
				end
			end
			for _, dungeon in config.dungeons do
				table.insert(goals, { kind = "run", name = dungeon.name, have = 0, need = 1 })
				table.insert(goals, {
					kind = "dungeon",
					name = dungeon.name,
					have = dungeon.level,
					need = dungeon.level,
				})
			end
			for _, goal in goals do
				local line = `{GoalRail.TEXT.horizons[3]}: {Hud.goal(config, goal)}` -- the longest
				t.expect(#line <= width, `{config.name}: "{line}" is over {width} characters`)
			end
		end
	end)
end
