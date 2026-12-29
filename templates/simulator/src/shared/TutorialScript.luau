--!strict
-- TutorialScript (#1756 C4): the locked first run of every minigame as a list of steps. Each
-- step is { id, text (at most 8 words), aim, until }: `aim` names what the overlay points at
-- (a Slots name for HUD or a workspace part name for the world), and `until` is the event the
-- minigame's server reports (Tutorials:advance) that moves the run on. The last step's event
-- finishes the tutorial. Defence keeps its own DefenceSync-driven tutor (#1729).
local TutorialScript = {}

export type Step = {
	id: string,
	text: string,
	aim: string?,
	input: { [string]: string }?,
	["until"]: string,
}

local S = function(
	id: string,
	text: string,
	aim: string?,
	event: string,
	input: { [string]: string }?
): Step
	return { id = id, text = text, aim = aim, input = input, ["until"] = event }
end

TutorialScript.STEPS = table.freeze({
	dive = {
		S("jump", "Step on the jump pad", "DiveJumpPad", "launch"),
		S("ring", "Steer through a glowing ring", nil, "ring"),
		S("flare", "Hold jump to flare before landing", "jumpButton", "flare"),
		S("land", "Land on the pad for a bonus", "DiveLandPad", "finish"),
	},
	rings = {
		S("first", "Fly through the first ring", nil, "ring"),
		S("chain", "Keep going before the trail fades", nil, "ring"),
		S("done", "Clear all five rings", nil, "finish"),
	},
	tangle = {
		S("watch", "Watch Gale Moth's marker", "TangleBar", "swing"),
		S("tap", "Tap the bar at centre", "TangleBar", "tap", {
			keyboard = "Press F at centre",
			gamepad = "Press R2 at centre",
		}),
		S("centre", "Closest to centre takes it", nil, "finish"),
	},
	race = {
		S("steer", "Lean to steer", nil, "steer"),
		S("ring", "Fly the rings", nil, "ring"),
		S("boost", "Tap to boost", "raceBoost", "boost"),
		S("draft", "Follow a kite to draft", nil, "draft"),
		S("finish", "Race the ghost to the line", nil, "finish"),
	},
	pinata = {
		S("hit", "Tap the storm to smash it", "StormPinata", "hit"),
		S("orb", "Catch the orbs that fall out", nil, "orb"),
		S("done", "Break it together for the prize", nil, "finish"),
	},
	gust = {
		S("catch", "Catch a falling star", "nextStar", "catch", {
			touch = "Use the stick: chase the star",
			keyboard = "Use WASD: chase the star",
			gamepad = "Use the left stick: chase the star",
		}),
		S("streak", "Catch three to build a chain", "nextStar", "streak"),
		S("done", "Catch stars before time ends", nil, "finish"),
	},
	obby = {
		S("start", "Jump onto the first step", "Step1", "step"),
		S("check", "Touch a flag to save your spot", nil, "checkpoint"),
		S("chest", "Reach the chest at the top", "ObbyChest", "finish"),
	},
	raid = {
		S("deck", "Stand on the raid deck", "RaidDeck", "join"),
		S("shield", "Hit the glowing shield plates", nil, "shield"),
		S("done", "Break every shield together", nil, "finish"),
	},
	rush = {
		S("earn", "Train to earn Breeze fast", "trainButton", "earn"),
		S("crown", "Top the board to wear the crown", nil, "finish"),
	},
} :: { [string]: { Step } })

-- The step list for a minigame, or nil when it has no scripted run.
function TutorialScript.steps(id: string): { Step }?
	return TutorialScript.STEPS[id]
end

-- The step `index` would be at after `event`: the same index when the event is not the
-- current step's, index + 1 when it is. Returns the new index and whether that finished it.
function TutorialScript.advance(id: string, index: number, event: string): (number, boolean)
	local steps = TutorialScript.STEPS[id]
	local step = steps and steps[index]
	if not step or step["until"] ~= event then
		return index, false
	end
	return index + 1, index + 1 > #steps
end

return table.freeze(TutorialScript)
