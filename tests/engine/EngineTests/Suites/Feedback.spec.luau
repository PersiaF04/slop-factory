-- Feedback.play builds its sound, bounce and number pop in the real engine.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local JestGlobals = require(ReplicatedStorage.Jest["@jsdotlua"]["jest-globals"])
local describe, expect, it = JestGlobals.describe, JestGlobals.expect, JestGlobals.it
local Feedback = require(ReplicatedStorage.Framework.Feedback)

describe("Feedback", function()
	it("plays a sound, bounces the target and pops the gain", function()
		local gui, target = Instance.new("ScreenGui"), Instance.new("TextButton")
		local at = Instance.new("Part")
		Feedback.play(gui, "Train", "reward", { amount = 1240, target = target, at = at })
		expect((gui:FindFirstChild("Train") :: Sound).SoundId).toBe(Feedback.plan("reward").sound)
		expect(target:FindFirstChild("FeedbackScale")).never.toBeNil()
		expect(at:FindFirstChildOfClass("ParticleEmitter")).never.toBeNil()
		expect((gui:FindFirstChildOfClass("TextLabel") :: TextLabel).Text).toBe("+1.2K")
		gui:Destroy()
		at:Destroy()
	end)
end)
