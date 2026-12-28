-- U4 (#1756): while the Minigame attribute is set, the shared watcher reports active, the
-- toast deck hides and queues its posts, and the onboarding hint reads paused.
local roblox = require("@lune/roblox")
local MinigameYield = require("../templates/simulator/src/client/ui/MinigameYield")
local OnboardingHint = require("../packages/framework/src/OnboardingHint")
local Toasts = require("../templates/simulator/src/client/ui/Toasts")
local ToastStack = require("../templates/simulator/src/shared/ToastStack")
local Theme = require("../templates/simulator/src/shared/Theme")

local ATTR = "Minigame"

local function fakePlayer()
	local attrs, signals = {}, {}
	return {
		GetAttribute = function(_, name)
			return attrs[name]
		end,
		SetAttribute = function(_, name, value)
			attrs[name] = value
			for _, fn in signals[name] or {} do
				fn(value)
			end
		end,
		GetAttributeChangedSignal = function(_, name)
			signals[name] = signals[name] or {}
			return {
				Connect = function(_, fn)
					table.insert(signals[name], fn)
					return { Disconnect = function() end }
				end,
			}
		end,
	}
end

local function toastEnv()
	return {
		rbx = roblox,
		theme = Theme,
		motion = {
			tween = function()
				return nil
			end,
			scale = function() end,
		},
		stack = ToastStack,
		bind = function()
			return function() end
		end,
	}
end

return function(t)
	t.test("the watcher fires at once, then on every set and clear of the attribute", function()
		local player = fakePlayer()
		local seen = {}
		MinigameYield.watch(player, ATTR, function(active)
			table.insert(seen, active)
		end)
		t.expect(#seen == 1 and seen[1] == false, "quiet until a session starts")
		player:SetAttribute(ATTR, "balloon")
		t.expect(seen[2] == true, "a session id reports active")
		player:SetAttribute(ATTR, nil)
		t.expect(seen[3] == false, "clearing resumes")
		t.expect(MinigameYield.active(player, ATTR) == false, "active reads the attribute")
		player:SetAttribute(ATTR, "")
		t.expect(MinigameYield.active(player, ATTR) == false, "an empty id is no session")
	end)

	t.test("toasts hide the deck and queue their posts until the session ends", function()
		local parent = roblox.Instance.new("Frame")
		local toasts = Toasts.new(toastEnv(), parent, { "event" })
		local function card(text: string): any
			for _, c in parent:GetChildren() do
				if c.Visible and c.Face.Text.Text == text then
					return c
				end
			end
			return nil
		end
		toasts.post("event", "first")
		t.expect(card("first") ~= nil, "a toast reads before the session")
		local player = fakePlayer()
		MinigameYield.watch(player, ATTR, toasts.yield)
		player:SetAttribute(ATTR, "balloon")
		t.expect(parent.Visible == false, "the deck hides while a session runs")
		toasts.post("event", "during")
		t.expect(card("during") == nil, "a session-time post holds, not shows")
		player:SetAttribute(ATTR, nil)
		t.expect(parent.Visible == true, "the deck returns on clear")
		t.expect(card("during") ~= nil, "the held post flushes after the session")
	end)

	t.test("the onboarding hint pauses on the attribute", function()
		local player = fakePlayer()
		t.expect(OnboardingHint.paused(player, ATTR) == false, "no session, no pause")
		player:SetAttribute(ATTR, "balloon")
		t.expect(OnboardingHint.paused(player, ATTR) == true, "a session pauses the hint")
		player:SetAttribute(ATTR, nil)
		t.expect(OnboardingHint.paused(player, ATTR) == false, "clearing resumes it")
		t.expect(OnboardingHint.paused(player, nil) == false, "no attribute, never paused")
	end)
end
