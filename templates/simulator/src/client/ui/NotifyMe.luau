--!strict
-- Notify Me (#888): the update board's prompt asks the client to RSVP the player to the
-- Experience Event named in workspace.NextUpdateEvent (the server writes it when spec
-- nextUpdate.eventId is set). Only a client may call PromptRSVPToEventAsync, so the server
-- plants the prompt and this module answers its PromptTriggered. Deps keep it Lune-testable.
local NotifyMe = {}

function NotifyMe.mount(
	deps: {
		prompts: any, -- ProximityPromptService
		social: any, -- SocialService
		eventId: () -> string?, -- reads workspace.NextUpdateEvent live
	}
)
	deps.prompts.PromptTriggered:Connect(function(prompt: any)
		if prompt.Name ~= "NotifyMe" then
			return
		end
		local id = deps.eventId()
		if id then
			pcall(deps.social.PromptRSVPToEventAsync, deps.social, id)
		end
	end)
end

return NotifyMe
