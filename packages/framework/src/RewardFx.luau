--!strict
-- Reward feedback layer (engagement UI kit, #295 part 18): number pops, a rolling currency
-- counter that eases instead of jumping, rarity-coloured reveal cards that slow-mo on rare
-- pulls, and server-wide toasts for other players' rare pulls (social proof). Rarities are
-- the spec's { name, weight } list, rarest last. Pacing goes through Accessibility.tween,
-- so reduced-motion players get instant feedback.

local Accessibility = require("./Accessibility")
local Spring = require("./Spring")
local Style = require("./Style")

local RewardFx = {}

-- At most this many reward widgets visible at once; a burst queues behind them.
RewardFx.MAX_VISIBLE = 3

-- Hex colours per rarity rank (mount code turns them into Color3 in game).
RewardFx.RANK_COLOURS = {
	"#bebec8", -- most common
	"#5aa5ff",
	"#c35fff",
	"#ffc33c", -- rarest
	"#9bf6ff", -- Impossible (#888's one-in-a-million): aurora white-blue above gold
}

-- 1-based rank of `name` inside the spec's rarity list, or nil when it isn't one.
function RewardFx.rank(rarities: { { name: string } }, name: string): number?
	for i, rarity in rarities do
		if rarity.name == name then
			return i
		end
	end
	return nil
end

-- A pull worth telling the whole server about: anything but the most common rarity.
function RewardFx.isToastWorthy(rarities: { { name: string } }, name: string): boolean
	local rank = RewardFx.rank(rarities, name)
	return rank ~= nil and rank > 1
end

-- Slow-mo seconds before a reveal card flips: none on the most common, longer the rarer it is.
function RewardFx.revealSeconds(rarities: { { name: string } }, name: string): number
	local rank = RewardFx.rank(rarities, name) or 1
	return math.min(1.8, (rank - 1) * 0.6)
end

-- The hex colour a reveal card and toast take for this rarity.
function RewardFx.rarityColour(rarities: { { name: string } }, name: string): string
	local rank = RewardFx.rank(rarities, name) or 1
	return RewardFx.RANK_COLOURS[math.min(#RewardFx.RANK_COLOURS, rank)]
end

-- What a number pop says for a gain or spend ("+25 Cash", "-10 Cash").
function RewardFx.popText(amount: number, currency: string): string
	return `{if amount >= 0 then "+" else ""}{amount} {currency}`
end

-- The rolling counter's displayed value at fraction `t` (0..1): eased cubic, so it visibly
-- counts up or down and never jumps. Ends exactly on `to`.
function RewardFx.counterValue(from: number, to: number, t: number): number
	local eased = 1 - (1 - math.clamp(t, 0, 1)) ^ 3
	return math.round(from + (to - from) * eased)
end

-- A rolling counter on a `bar` spring (#580): each step retargets the same spring at the
-- latest total, so a burst of coins speeds one count up instead of queueing tweens, and it
-- never steps backwards on a rising total. Reduced motion shows the total at once.
export type Counter = { spring: Spring.Spring }

function RewardFx.counter(value: number): Counter
	return { spring = Spring.new(value, Style.MOTION.bar.damping, Style.MOTION.bar.frequency) }
end

function RewardFx.counterStep(
	counter: Counter,
	total: number,
	dt: number,
	settings: Accessibility.Settings?
): number
	local spring = counter.spring
	Spring.step(spring, total, dt)
	if (settings and settings.reducedMotion) or math.abs(spring.position - total) < 0.5 then
		spring.position, spring.velocity = total, 0
	end
	return math.round(spring.position)
end

-- A rolling counter's state: what it shows, easing from `from` to the latest target `to`
-- since `at`. Retargeting mid-roll starts from the value on screen, so it never jumps.
export type Roll = { from: number, to: number, at: number, shown: number }

function RewardFx.roller(value: number): Roll
	return { from = value, to = value, at = 0, shown = value }
end

-- Advances `roll` to `now` towards `target` over `seconds` (0 snaps: reduced motion) and
-- returns the value to show.
function RewardFx.roll(roll: Roll, target: number, now: number, seconds: number): number
	if target ~= roll.to then
		roll.from, roll.to, roll.at = roll.shown, target, now
	end
	local t = if seconds <= 0 then 1 else (now - roll.at) / seconds
	roll.shown = RewardFx.counterValue(roll.from, roll.to, t)
	return roll.shown
end

-- At most MAX_VISIBLE items show at once; the rest stay queued for later slots.
function RewardFx.take(queue: { any }, max: number?): { any }
	local shown = math.min(#queue, max or RewardFx.MAX_VISIBLE)
	return table.move(queue, 1, shown, 1, {})
end

-- The toast for another player's pull: only toast-worthy rarities reach this.
function RewardFx.toastText(playerName: string, itemName: string, rarity: string): string
	return `{playerName} pulled {rarity} {itemName}!`
end

-- Server: tell every client about this pull when it is toast-worthy. `remote` is the
-- RewardToast RemoteEvent (a fake in specs); returns true when it fired. `id` (optional) is
-- the item's id, so a client can draw its art.
function RewardFx.toast(
	remote: any,
	rarities: { { name: string } },
	event: { player: string, item: string, rarity: string, id: string? }
): boolean
	if not RewardFx.isToastWorthy(rarities, event.rarity) then
		return false
	end
	remote:FireAllClients({
		player = event.player,
		item = event.item,
		rarity = event.rarity,
		id = event.id,
	})
	return true
end

-- Client: spawn a scale-sized number pop that floats up and fades; reduced motion shows it
-- briefly without the float. `settings` is Accessibility.get(data).
function RewardFx.pop(gui: Instance, settings: Accessibility.Settings, text: string, hex: string?)
	local seconds = Accessibility.tween(settings, 0.8)
	local label = Instance.new("TextLabel")
	label.Name, label.AnchorPoint = "RewardPop", Vector2.new(0.5, 1)
	label.Position, label.Size = UDim2.fromScale(0.5, 0.45), UDim2.fromScale(0.3, 0.06)
	label.BackgroundTransparency, label.TextScaled = 1, true
	label.TextColor3, label.Text = hex and Color3.fromHex(hex) or Color3.new(1, 1, 1), text
	local size = Instance.new("UITextSizeConstraint")
	size.MinTextSize, size.Parent = 14, label
	label.Parent = gui
	task.delay(math.max(seconds, 0.3), label.Destroy, label)
	return label
end

return RewardFx
