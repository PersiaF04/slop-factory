--!strict
-- Off-board prompts yield to a Critter Defence run (playtest, 12-30: a stray "Interact"
-- prompt from outside showed over the board). While the Minigame mark reads "defence",
-- every enabled ProximityPrompt outside the arena is disabled on this client; the ones
-- this module turned off come back when the mark clears (a quit, a respawn, the run's
-- end). Prompts that stream in mid-run are hidden after their own enabler has run.
local DefencePrompts = {}

DefencePrompts.ATTR = "Minigame" -- MinigameSession.ATTR, kept a literal so specs need no game
DefencePrompts.ID = "defence"

export type Deps = {
	root: Instance, -- where prompts live (workspace)
	arena: () -> Instance?, -- the DefenceArena model: its prompts are the board's own
	active: () -> string?, -- the Minigame mark now
	watch: (fn: () -> ()) -> (), -- the mark changed
	added: (fn: (inst: Instance) -> ()) -> (), -- root.DescendantAdded
	defer: (fn: () -> ()) -> (), -- task.defer
}

function DefencePrompts.new(d: Deps)
	local on, hidden = false, {} :: { [ProximityPrompt]: boolean }
	local function hide(inst: Instance)
		if not (on and inst:IsA("ProximityPrompt")) then
			return
		end
		local prompt = inst :: ProximityPrompt
		if not prompt.Enabled then
			return
		end
		local arena = d.arena()
		if not (arena and prompt:IsDescendantOf(arena)) then
			prompt.Enabled, hidden[prompt] = false, true
		end
	end
	local function check()
		local now = d.active() == DefencePrompts.ID
		if now == on then
			return
		end
		on = now
		if on then
			for _, inst in d.root:GetDescendants() do
				hide(inst)
			end
		else
			for prompt in hidden do
				prompt.Enabled = true
			end
			hidden = {}
		end
	end
	d.watch(check)
	d.added(function(inst)
		d.defer(function()
			hide(inst)
		end)
	end)
	check() -- a run already live when the client mounted
	return { check = check }
end

function DefencePrompts.mount(player: Player, root: Instance, arena: () -> Instance?)
	return DefencePrompts.new({
		root = root,
		arena = arena,
		active = function()
			return player:GetAttribute(DefencePrompts.ATTR) :: string?
		end,
		watch = function(fn)
			player:GetAttributeChangedSignal(DefencePrompts.ATTR):Connect(fn)
		end,
		added = function(fn)
			root.DescendantAdded:Connect(fn)
		end,
		defer = function(fn)
			task.defer(fn)
		end,
	})
end

return DefencePrompts
