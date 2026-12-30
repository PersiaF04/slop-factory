--!strict
-- Analytics events. Builds plain records and hands them to a sink; the default sink
-- forwards them to AnalyticsService. Event names are documented in docs/analytics.md.

export type Event = { kind: string, name: string, value: number?, fields: { [string]: any }? }
export type Sink = (player: any, event: Event) -> ()

local Analytics = {}

Analytics.ONBOARDING = { "Joined", "FirstCollect", "FirstUpgrade", "FirstPurchase", "FirstRebirth" }
Analytics.CUSTOM = {
	"Rebirth",
	"LevelUp",
	"Purchase",
	"SessionEnded",
	"RemoteRejected",
	"TimeToFirstReward",
	"TutorialDropOff",
	"OnboardingStep",
	"OnboardingDone",
	"OnboardingSkipped",
	"OnboardingDropOff",
	"OnboardingSkipButton",
	"ClipJoin",
	"Transformed",
	"RaidCleared",
	"DuelWon",
	"TierUnlocked",
	"DailyStreak",
	"Evolved",
	"Released",
	"Tamed",
	"Traded",
	"OfflineBond",
	"DailyQuestClaimed",
	"WeeklyQuestClaimed",
	"PerkBought",
	"ZoneMapOpened",
	"ZoneMapFlew",
	"FriendsInServer",
	"InvitePrompted",
	"InviteSent",
	"PartyInServer",
	"CodesOpened",
	"CodeRedeemed",
	"CodeRejected",
	"GroupJoinPrompted",
	"GroupRewardClaimed",
	"GroupRewardNotMember",
	"KiteLockerOpened",
	"KiteEquipped",
	"CritterEquipBest",
	"CritterLocked",
	"CritterReleased",
	"RarePull",
	"IndexZoneComplete",
	"HatchRevealWatched", -- the hatch reveal funnel (#1140)
	"HatchRevealSkipped",
	"AchievementUnlocked",
	"AchievementsEarned",
	"SettingChanged",
	"SessionUnder3m",
	"Session3to8m",
	"Session8to12m",
	"Session12to20m",
	"SessionOver20m",
	"SpinWon",
	"RaidJoined",
	"RaidWon",
	"RaidLost",
	"AfkOrbPopped",
	"AfkLeft",
	"LeaderboardViewed",
	"LeaderboardBest",
	"PaidRandomRestricted",
	"SpinFixed",
	"WelcomeShown",
	"WelcomeClaimed",
	"WelcomeAutoPaid",
	"ActionStackOpened",
	"ActionStackRebirthReady",
	"ZoneBarOpened", -- the HUD's zone bar (#1205): a tap, and one while its next zone is affordable
	"ZoneBarReady",
	"PadNavStarted", -- gamepad navigation (#1195): a session on a pad, cards opened, B closes
	"PadCardOpened",
	"PadBackClosed",
	"MiniMapShown",
	"ZoneGateUnlock", -- the hub's zone gates (#1193): a buy, or a flight, asked at a gate
	"ZoneGateTravel",
	"FunnelJoined", -- the first-session funnel (#1756): each once ever per save (server/Funnel)
	"FunnelTrained",
	"FunnelHatched",
	"FunnelMinigame",
	"FunnelRebirth",
	"TutorStarted", -- each minigame's locked tutorial (#1756): once per game per save (server/Funnel.tutor)
	"TutorFinished",
	"TutorSkipped",
	"ScriptError", -- live error reports (#1756): Errors sends these straight to AnalyticsService
	"ErrorsSuppressed",
}
-- Each session also logs 1 to the band its length falls in (`upTo` seconds, exclusive), so the
-- nightly verdict (tools/analytics) can count bounces before 180 s and find the median band.
-- The edges are the verdict's bars: 3 min bounce, 8 min keep, the 12-20 min scale band.
Analytics.SESSION_BANDS = {
	{ name = "SessionUnder3m", upTo = 180 },
	{ name = "Session3to8m", upTo = 480 },
	{ name = "Session8to12m", upTo = 720 },
	{ name = "Session12to20m", upTo = 1200 },
	{ name = "SessionOver20m", upTo = math.huge },
}
-- The tutorial ends at this onboarding step; leaving before it logs TutorialDropOff.
Analytics.TUTORIAL_END = "FirstUpgrade"

-- The platform and clip variant in a promo post's launchData ("clip:<platform>:<variant>",
-- written by tools/trailer/attribution.luau), or nil for anything else.
function Analytics.clipSource(launchData: any): (string?, string?)
	if type(launchData) ~= "string" then
		return nil, nil
	end
	return string.match(launchData, "^clip:(%w+):([%w%-]+)$")
end

local function robloxSink(player: any, event: Event)
	local service = (game :: any):GetService("AnalyticsService")
	local f: { [string]: any } = event.fields or {}
	if event.kind == "onboarding" then
		service:LogOnboardingFunnelStepEvent(player, event.value, event.name)
	elseif event.kind == "economy" then
		local flow = (Enum :: any).AnalyticsEconomyFlowType[f.flow]
		service:LogEconomyEvent(player, flow, f.currency, event.value, f.balance, event.name, f.sku)
	else
		local keys = (Enum :: any).AnalyticsCustomFieldKeys
		local custom = f.platform
			and { [keys.CustomField01.Name] = f.platform, [keys.CustomField02.Name] = f.clip }
		service:LogCustomEvent(player, event.name, event.value, custom)
	end
end

function Analytics.new(sink: Sink?, clock: (() -> number)?)
	local send = sink or robloxSink
	local now = clock or os.clock
	local stepsDone: { [any]: { [number]: boolean } } = {}
	local joinedAt: { [any]: number } = {}
	local self = {}

	-- Each onboarding step is logged at most once per player per server.
	function self.onboarding(player: any, stepName: string)
		local step = table.find(Analytics.ONBOARDING, stepName)
		assert(step, `unknown onboarding step {stepName}`)
		local done: { [number]: boolean } = stepsDone[player] or {}
		stepsDone[player] = done
		if not done[step] then
			done[step] = true
			send(player, { kind = "onboarding", name = stepName, value = step })
			if stepName == "FirstCollect" and joinedAt[player] then
				self.custom(player, "TimeToFirstReward", now() - joinedAt[player])
			end
		end
	end

	-- flow is "Source" (earned) or "Sink" (spent); transaction e.g. "Gameplay", "Shop".
	function self.economy(
		player: any,
		flow: string,
		currency: string,
		amount: number,
		balance: number,
		transaction: string,
		sku: string?
	)
		assert(flow == "Source" or flow == "Sink", "flow must be Source or Sink")
		local fields = { flow = flow, currency = currency, balance = balance, sku = sku }
		send(player, { kind = "economy", name = transaction, value = amount, fields = fields })
	end

	function self.custom(player: any, name: string, value: number?)
		assert(table.find(Analytics.CUSTOM, name), `undocumented event {name}`)
		send(player, { kind = "custom", name = name, value = value })
	end

	-- Also logs ClipJoin when the player came in through a promo post's deep link.
	function self.joined(player: any)
		joinedAt[player] = now()
		self.onboarding(player, "Joined")
		local ok, data = pcall(function()
			return player:GetJoinData()
		end)
		local platform, clip =
			Analytics.clipSource(ok and type(data) == "table" and data.LaunchData)
		if platform then
			local fields = { platform = platform, clip = clip }
			send(player, { kind = "custom", name = "ClipJoin", value = 1, fields = fields })
		end
	end

	-- Logs session length in seconds and its band, and the last step reached if the player leaves
	-- mid-tutorial, then forgets the player.
	function self.left(player: any)
		local started = joinedAt[player]
		if started then
			local seconds = now() - started
			self.custom(player, "SessionEnded", seconds)
			for _, band in Analytics.SESSION_BANDS do
				if seconds < band.upTo then
					self.custom(player, band.name, 1)
					break
				end
			end
			local done: { [number]: boolean } = stepsDone[player] or {}
			local tutorialEnd = table.find(Analytics.ONBOARDING, Analytics.TUTORIAL_END) :: number
			if not done[tutorialEnd] then
				local reached = 0
				while done[reached + 1] do
					reached += 1
				end
				self.custom(player, "TutorialDropOff", reached)
			end
		end
		joinedAt[player], stepsDone[player] = nil, nil
	end

	return self
end

return Analytics
