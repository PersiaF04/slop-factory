--!strict
-- The compulsion UI kit's quality gate (#295 part 22): the static checks every adopted
-- template's client must pass. Templates opt in by joining ADOPTED in UiGate.spec.luau
-- as their #295 lift mounts the kit; the gate then keeps them honest.

local Rules = require("./Rules")

local UiKit = {}

-- The kit modules an adopted client mounts (session hooks land with part 20).
UiKit.MODULES = { "GoalRail", "RewardFx", "SessionHooks" }

-- The engine shot spec an adopted template carries: it builds its HUD at each layout
-- preset — phone, tablet, console — and asserts the safe area holds it.
UiKit.DEVICES = { "phonePortrait", "tablet", "console" }

-- Kit modules the client source never requires.
function UiKit.missingMounts(source: string): { string }
	local missing = {}
	for _, name in UiKit.MODULES do
		if not string.find(source, name, 1, true) then
			table.insert(missing, name)
		end
	end
	return missing
end

-- Device-rule findings on the client source (44 pt touch targets among them).
function UiKit.deviceFindings(source: string)
	return Rules.check("client", source)
end

-- The core action is reachable in one tap when the client binds it through
-- device/Actions: that binding draws the always-on touch button. True when it doesn't.
function UiKit.coreActionMissing(source: string): boolean
	return string.find(source, "Actions%.bind%(") == nil
		and string.find(source, "Actions%.register%(") == nil
end

-- The engine shot-spec path a template's UI gate coverage lives in.
function UiKit.shotSpec(template: string): string
	return `tests/engine/EngineTests/Suites/{template}Ui.spec.luau`
end

return UiKit
