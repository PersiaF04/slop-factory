--!strict
-- Menu panels never open on join (#746): a panel opens from its own button, and a ready
-- daily-reward claim surfaces as a badge or toast, not a blocking panel. Today only
-- StreakPanel.mount can open by itself (its join auto-open when a claim is ready); a
-- client either mounts it with `menu = true` (button only) or suppresses the auto-open
-- into a badge — every such watcher marks a tap on the button with `MouseButton1Down`.
local JoinOpen = {}

function JoinOpen.check(source: string): { string }
	local findings = {}
	local badge = string.find(source, "MouseButton1Down") ~= nil
	for call in string.gmatch(source, "StreakPanel%.mount%b()") do
		if not string.find(call, "menu%s*=%s*true") and not badge then
			table.insert(
				findings,
				"StreakPanel mounts without menu = true or a MouseButton1Down badge watch: a ready claim opens the panel on join"
			)
		end
	end
	return findings
end

return JoinOpen
