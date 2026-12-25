-- Minimal Lune test runner: `lune run tests`. Add new spec modules to SPECS.
local process = require("@lune/process")

local SPECS = {
	Version = require("./Version.spec"),
	FactoryCli = require("./FactoryCli.spec"),
	Architecture = require("./Architecture.spec"),
	TrailerPlan = require("./TrailerPlan.spec"),
	TrailerClips = require("./TrailerClips.spec"),
	TrailerSeries = require("./TrailerSeries.spec"),
	TrailerExport = require("./TrailerExport.spec"),
	TrailerCalendar = require("./TrailerCalendar.spec"),
	TrailerPackage = require("./TrailerPackage.spec"),
	TrailerAudio = require("./TrailerAudio.spec"),
	TrailerThumbnails = require("./TrailerThumbnails.spec"),
	TrailerPreviews = require("./TrailerPreviews.spec"),
	Guard = require("./Guard.spec"),
	Remote = require("./Remote.spec"),
	Analytics = require("./Analytics.spec"),
	SaveSchema = require("./SaveSchema.spec"),
	SaveFixtures = require("./SaveFixtures.spec"),
	Backup = require("./Backup.spec"),
	Saves = require("./Saves.spec"),
	Vendor = require("./Vendor.spec"),
	Economy = require("./Economy.spec"),
	Rebirth = require("./Rebirth.spec"),
	Receipts = require("./Receipts.spec"),
	Catalogue = require("./Catalogue.spec"),
	Monetization = require("./Monetization.spec"),
	Collectibles = require("./Collectibles.spec"),
	Inventory = require("./Inventory.spec"),
	Trades = require("./Trades.spec"),
	Simulator = require("./Simulator.spec"),
	Dashboard = require("./Dashboard.spec"),
	FactorySchema = require("./FactorySchema.spec"),
	FactorySpec = require("./FactorySpec.spec"),
	FactoryGolden = require("./FactoryGolden.spec"),
	IdeasRank = require("./IdeasRank.spec"),
	IdeasDraft = require("./IdeasDraft.spec"),
	Ideas = require("./Ideas.spec"),
	FactoryCommon = require("./FactoryCommon.spec"),
	Obby = require("./Obby.spec"),
	Collector = require("./Collector.spec"),
	Tycoon = require("./Tycoon.spec"),
	Heist = require("./Heist.spec"),
	CollectorView = require("./CollectorView.spec"),
	AssetsPng = require("./AssetsPng.spec"),
	Grow = require("./Grow.spec"),
	Odds = require("./Odds.spec"),
	RandomPolicy = require("./RandomPolicy.spec"),
	OddsGate = require("./OddsGate.spec"),
	Tame = require("./Tame.spec"),
	Raise = require("./Raise.spec"),
	Audience = require("./Audience.spec"),
	AnalyticsTiers = require("./AnalyticsTiers.spec"),
	Maturity = require("./Maturity.spec"),
	ContentLint = require("./ContentLint.spec"),
	Text = require("./Text.spec"),
	TextGate = require("./TextGate.spec"),
	Rng = require("./Rng.spec"),
	Rpg = require("./Rpg.spec"),
	RpgCombat = require("./RpgCombat.spec"),
	RpgGear = require("./RpgGear.spec"),
	RpgQuests = require("./RpgQuests.spec"),
	RpgParty = require("./RpgParty.spec"),
	RpgDungeon = require("./RpgDungeon.spec"),
	Defense = require("./Defense.spec"),
	DefenseSim = require("./DefenseSim.spec"),
	DefenseMeta = require("./DefenseMeta.spec"),
	FactoryDefense = require("./FactoryDefense.spec"),
	FriendBonus = require("./FriendBonus.spec"),
	Invites = require("./Invites.spec"),
	Visits = require("./Visits.spec"),
	FactorySocial = require("./FactorySocial.spec"),
	AssetsOpenCloud = require("./AssetsOpenCloud.spec"),
	AssetsPlan = require("./AssetsPlan.spec"),
	Publish = require("./Publish.spec"),
	PublishBadges = require("./PublishBadges.spec"),
	LuauExec = require("./LuauExec.spec"),
	Localization = require("./Localization.spec"),
	HardcodedUi = require("./HardcodedUi.spec"),
	AssetsCommand = require("./AssetsCommand.spec"),
	Distinct = require("./Distinct.spec"),
	IpGuard = require("./IpGuard.spec"),
	Cast = require("./Cast.spec"),
	Fighter = require("./Fighter.spec"),
	FighterRaid = require("./FighterRaid.spec"),
	Style = require("./Style.spec"),
	Device = require("./Device.spec"),
	Actions = require("./Actions.spec"),
	Onboarding = require("./Onboarding.spec"),
	DeviceRules = require("./DeviceRules.spec"),
	DeviceCheck = require("./DeviceCheck.spec"),
	AnalyticsVerdict = require("./AnalyticsVerdict.spec"),
	DailyStreak = require("./DailyStreak.spec"),
	Readme = require("./Readme.spec"),
	LiveEvents = require("./LiveEvents.spec"),
	RemoteConfig = require("./RemoteConfig.spec"),
	LiveOps = require("./LiveOps.spec"),
	AnalyticsQuery = require("./AnalyticsQuery.spec"),
	AnalyticsJob = require("./AnalyticsJob.spec"),
	Errors = require("./Errors.spec"),
	Badges = require("./Badges.spec"),
	ArtManifest = require("./ArtManifest.spec"),
	ArtImport = require("./ArtImport.spec"),
	Palette = require("./Palette.spec"),
	Accessibility = require("./Accessibility.spec"),
	Models = require("./Models.spec"),
	MapKit = require("./MapKit.spec"),
	DefenseKit = require("./DefenseKit.spec"),
	CollectorKit = require("./CollectorKit.spec"),
	ObbyKit = require("./ObbyKit.spec"),
	Leaderboards = require("./Leaderboards.spec"),
	EngineShard = require("./EngineShard.spec"),
}

local passed, failed = 0, 0

for suite, spec in SPECS do
	spec({
		test = function(name: string, fn: () -> ())
			local ok, err = pcall(fn)
			if ok then
				passed += 1
			else
				failed += 1
				print(`FAIL {suite}: {name}\n  {err}`)
			end
		end,
		expect = function(condition: any, message: string?)
			if not condition then
				error(message or "expectation failed", 2)
			end
		end,
	})
end

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 and passed > 0 then 0 else 1)
