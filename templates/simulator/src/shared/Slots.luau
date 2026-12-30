--!strict
-- Simulator HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out on every landscape screen (shared/Orientation). Every slot
-- declares its longest line (`text`: characters, lines), so Fit fails CI when one clips or
-- overlaps another (#722). The middle stays clear for the character (#778). Persia's 12-27
-- layout: counters top-left, the menu as a 2x2 block of tiles on the left, the action column
-- (Friends, Rebirth, Quests, Journey: #1206) on the right with the jump button under it, and
-- Train at the bottom centre. Open cards and pop-ups are overlays drawn on top.

local ActionStack = require("./ActionStack")

local function slot(
	w: number,
	h: number,
	x: number,
	y: number,
	ax: number,
	ay: number,
	chars: number
): any
	return { size = { w, h }, pos = { x, y }, anchor = { ax, ay }, text = { chars } }
end

-- Buttons hang from their bottom centre, as the thumb-zone row does.
local function tap(w: number, h: number, x: number, y: number, chars: number): any
	local s = slot(w, h, x, y, 0.5, 1, chars)
	s.tap = true
	return s
end

-- The left menu block, two tiles a row: 44 pt tall even on a landscape phone.
local function menu(i: number): any
	local col, row = (i - 1) % 2, (i - 1) // 2
	return tap(0.102, 0.18, 0.07 + col * 0.11, 0.38 + row * 0.195, 8) -- "Critters"
end

-- The right-hand action stack (#1206): one column of Friends, Rebirth, Quests and Journey tiles
-- above the jump button; shared/ActionStack lays the tiles out inside it and measures each one.
local stack = ActionStack.SLOT
local actionStack = slot(stack.size[1], stack.size[2], stack.pos[1], stack.pos[2], 1, 1, 7)
actionStack.tap = true

-- Train at the bottom centre, left of the jump button (tests/SimulatorLayout.spec.luau).
local train = tap(0.28, 0.16, 0.5, 0.975, 5)

-- The goal line: one goal, the next thing to do (GoalRail shows the first of its slots).
local goals = slot(0.5, 0.058, 0.5, 0.286, 0.5, 0, 26) -- "Buy Bigger Kite Lv 16"; the fill shows progress
goals.step, goals.count = { 0, 0.065 }, 1

-- The open menu card and the zone pop-up draw over the HUD and share the front. A card is
-- 0.92 of the safe area (client/ui/Layers.PANEL, capped at 520 px) and scrolls when short.
local panel = slot(0.92, 0.92, 0.5, 0.5, 0.5, 0.5, 30)
panel.overlay, panel.group = true, "front"
-- On a portrait screen the same card is a bottom sheet (#1197, shared/Sheet): full width, hung
-- from the bottom edge, 0.72 of the safe area tall, so its rows and close sit in thumb reach.
local sheet = slot(1, 0.72, 0.5, 1, 0.5, 1, 30)
sheet.overlay, sheet.group = true, "front"
local unlock = slot(0.6, 0.15, 0.5, 0.3, 0.5, 0.5, 20) -- "Windy Cliffs x2"
unlock.overlay, unlock.group = true, "front"
-- The sky-zone card (#1142): a full-width torn-paper strip on the Transition layer, the zone
-- name over its altitude, in the front group with the unlock pop-up it may pass over.
local zoneCard = slot(1, 0.24, 0.5, 0.3, 0.5, 0.5, 26) -- "Black Hole Bouncy Castle"
zoneCard.text[2], zoneCard.overlay, zoneCard.group = 2, true, "front"
-- First zone arrival (#1756): the big name card mid-screen, over the strip card a band
-- crossing may also be playing.
local zoneArrival = slot(0.86, 0.3, 0.5, 0.44, 0.5, 0.5, 26)
zoneArrival.text[2], zoneArrival.overlay, zoneArrival.group = 2, true, "front"
-- Breeze Rush (#846, #1756): the crown leaderboard pill — the live top-3 + own rank while a
-- round runs — hung from the top band's centre like the other event overlays; it draws over
-- the HUD in the same front group.
local rushBoard = slot(0.56, 0.24, 0.5, 0.02, 0.5, 0, 24) -- "3. Playername12345678 999.9K"
rushBoard.text[2], rushBoard.overlay, rushBoard.group = 4, true, "front"
-- Kite Race (#888): a live place + progress pill while a round runs, under the AFK banner.
local raceLine = slot(0.56, 0.06, 0.5, 0.7, 0.5, 0, 24) -- "#2 of 5 · 640/1500"
-- Win pop-ups (#973): Rush's winner and Race's podium share one slim toast under the
-- notice line — never mid-screen, hidden after 4 s. A front overlay, so it may sit over
-- the measured lines beneath it.
local toast = slot(0.6, 0.12, 0.5, 0.21, 0.5, 0, 26)
toast.text[2], toast.overlay, toast.group = 2, true, "front"
-- The Patchwork raid HUD (#1189, #1756 A3): the Iron Sovereign's phase card (the three steps,
-- name and clock, the phase's progress, a 2x2 party grid) under the goal line between the
-- side columns, and the victory / defeat card with its MVP rows centred. Both only show
-- around a raid, so they draw over the HUD as front overlays.
local raidBoss = slot(0.5, 0.24, 0.5, 0.8, 0.5, 1, 24) -- "Dive through the rings!"
raidBoss.text[2], raidBoss.overlay, raidBoss.group = 4, true, "front"
-- Tall enough on a landscape phone for four contribution bars clear of OK (#2030).
local raidCard = slot(0.62, 0.8, 0.5, 0.5, 0.5, 0.5, 22) -- "Tap a shield pad to join"
raidCard.text[2], raidCard.overlay, raidCard.group = 6, true, "front"
-- The rare-pull banner (#1186): a ticket that drops in at the top centre while anyone's rare
-- pull shows (client/ui/RareBanner caps it at 600x84 px). A front overlay: it may sit over the
-- counters for its few seconds.
local pullBanner = slot(0.92, 0.2, 0.5, 0.02, 0.5, 0, 34) -- "Legendary Toastmaster Drake x3" + stub
pullBanner.text[2], pullBanner.overlay, pullBanner.group = 2, true, "front"
-- Tangle duels (#852 G): the swinging-marker bar both tangled players tap, over the HUD.
local tangleBar = slot(0.6, 0.12, 0.5, 0.5, 0.5, 0.5, 22) -- "Tap when it's centred!"
tangleBar.overlay, tangleBar.group = true, "front"
-- The duel window's centred countdown (#1756): the raceCount pattern — big digits for the
-- seconds left to tap, a front overlay with the bar.
local tangleCount = slot(0.26, 0.3, 0.5, 0.42, 0.5, 0.5, 3) -- "3" .. "1"
tangleCount.overlay, tangleCount.group = true, "front"
-- The level-up celebration (#1185): badge, ribbon and two reward chips under the top bars for
-- under 2 s (smaller and higher since Persia's 12-27 round), a front overlay; tapping it skips.
local levelUp = slot(0.55, 0.42, 0.5, 0.12, 0.5, 0, 27) -- "New kite: Giant Rubber Duck"
levelUp.text[2], levelUp.overlay, levelUp.group = 4, true, "front"
-- Achievement toasts (#1201): a slim paper card hanging from the top centre, over the counters
-- and Journey while it shows: a kicker, the title and one line of description.
local achievement = slot(0.72, 0.22, 0.5, 0.02, 0.5, 0, 30) -- "Hatch your first sky critter"
achievement.text[2], achievement.overlay, achievement.group = 3, true, "front"
-- Kite Dive (#1167): while diving, a speed and rings meter under the goal line and the Open
-- kite button on Train's spot (bottom centre, clear of the column); then the result card with the
-- best-dive board. All front overlays: they draw over the HUD only during and after a dive.
local diveMeter = slot(0.62, 0.06, 0.5, 0.36, 0.5, 0, 24) -- "Rings 6/6 · 140 studs/s"
local diveFlare = slot(0.28, 0.16, 0.5, 0.975, 0.5, 1, 9) -- "Open kite", on Train's spot
diveFlare.tap = true
local diveCard = slot(0.6, 0.62, 0.5, 0.52, 0.5, 0.5, 24) -- "1. Playername1234 · 1150"
diveCard.text[2] = 9 -- grade, rings, pay, the board title and its 5 rows
for _, s in { diveMeter, diveFlare, diveCard } do
	s.overlay, s.group, s.dive = true, "front", true
end
-- Kite Dive courses (#1842 V3): the altitude strip on the right edge (the good and perfect
-- bands paint on it), the ring combo chip under the top HUD, and the landing replay strip.
local diveBand = slot(0.045, 0.42, 0.962, 0.32, 0.5, 0, 0)
local diveCombo = slot(0.62, 0.07, 0.5, 0.29, 0.5, 0, 18) -- "Rings 20/20 · ×9.9"
local diveReplay = slot(0.7, 0.16, 0.5, 0.86, 0.5, 0.5, 20) -- "Bullseye! · 1,240 ★★☆"
diveReplay.text[2] = 2
for _, s in { diveBand, diveCombo, diveReplay } do
	s.overlay, s.group, s.dive = true, "front", true
end
-- Kite Race (#1853 R3): the countdown, the BOOST button and the placement card. Front
-- overlays: during a race they draw over the HUD they replace. The 3-2-1 sits centred
-- (#1862). The race line itself moved into the Roblox top bar's strip (#1862 relayout) —
-- RaceHud draws on the Topbar layer in Offset px, so it has no slot here.
local raceCount = slot(0.26, 0.3, 0.5, 0.42, 0.5, 0.5, 3) -- the big centred 3-2-1
local raceCard = slot(0.6, 0.5, 0.5, 0.52, 0.5, 0.5, 22) -- "2nd · 1:32.40 · +1.2 s"
raceCard.text[2] = 4
-- The stray / wrong-way banner (#1902 R11): one at a time in the top band, never mid-view.
local raceAlerts = slot(0.34, 0.16, 0.5, 0.02, 0.5, 0, 16) -- "Wrong way" / "Back in 3"
-- The pre-race lobby card: two seat columns, high enough to clear the phone thumb zones.
local raceLobby = slot(0.6, 0.4, 0.5, 0.035, 0.5, 0, 37) -- "Track of the Day · Jelly Canopy Weave"
raceLobby.text[2] = 6
-- The progress minimap: one slim full-width strip in the top band — eight racer
-- dots by progress, the local player in premium gold (ui/RaceMinimap). No text.
local raceMinimap = slot(0.96, 0.06, 0.5, 0.02, 0.5, 0, 0)
for _, s in { raceCount, raceCard, raceAlerts, raceLobby, raceMinimap } do
	s.overlay, s.group, s.race = true, "front", true
end
-- Critter Defence (#1611): the edge HUD while a run is joined — the Anchor's shared lives
-- and the player's run Breeze top-left under the balances, the wave and the GO early call
-- top-right beside the notice line. Front overlays: during a run they may sit over the
-- transient notice and the action stack's corner, and they draw only while joined.
local defenceWave = slot(0.26, 0.16, 0.98, 0.107, 1, 0, 16) -- "Wave 30" + "+25 Breeze early"
defenceWave.text[2] = 2
-- The cluster's second row under the card: the pace chips left, the GO disc right.
-- GO's countdown is the ring around the disc, not digits in it — "GO! 15" overflowed
-- the card's chip row on every capture, and the pace chip floated detached below.
local defencePace = slot(0.19, 0.16, 0.86, 0.285, 1, 0, 12) -- "1×" + "Vote to skip"
defencePace.tap = true
local defenceGo = slot(0.1, 0.17, 0.98, 0.285, 1, 0, 3) -- the GO disc + countdown ring
defenceGo.tap = true
local defenceNext = slot(0.36, 0.06, 0.98, 0.475, 1, 0, 28) -- icon "×N" chips + BOSS tab
-- And top-centre on boss waves only: the Sovereign walker's pooled HP bar.
local defenceBoss = slot(0.4, 0.06, 0.5, 0.175, 0.5, 0, 24) -- "Sovereign Walker" + fill
-- The wave banner (#2034): top-centre for a beat as each wave starts, above the boss bar.
local defenceBanner = slot(0.36, 0.11, 0.5, 0.02, 0.5, 0, 16) -- "Wave 30 · BOSS"
-- Storm Breaker (#1830): the server-wide HP bar while the storm warns and fights, top
-- centre beside the level chip.
local stormBar = slot(0.8, 0.16, 0.5, 0.02, 0.5, 0, 30) -- "Storm 264/400 · Phase 2 · 1:12"
stormBar.overlay, stormBar.group = true, "front" -- up only while the storm warns or fights
-- The tutorial's hint pill (#1611, #1893): a small line just above the tray, only while
-- a guided step has words for it — the "Put a critter here" bar is this pill. Bottom-
-- anchored: TutorOverlay fixes the pill's height in px and the pill must grow UP, never
-- down into the tray's band (HD capture, 12-29).
local defenceTutor = slot(0.4, 0.06, 0.5, 0.805, 0.5, 1, 28)
-- The place-anywhere chips (#1893 L3): the why chip over Cancel/Build, bottom-right.
local defencePlace = slot(0.34, 0.15, 0.98, 0.78, 1, 1, 16) -- "On the path" + Cancel/Build
-- Quit (playtest, 12-30): top-left under the strip, clear of the thumbstick and jump; the
-- confirm card centres over the board until Quit or Stay (44 px+ on the 390 px phone).
local defenceQuit = slot(0.12, 0.15, 0.01, 0.03, 0, 0, 4) -- "Quit"
defenceQuit.tap = true
local defenceQuitAsk = slot(0.44, 0.38, 0.5, 0.45, 0.5, 0.5, 15) -- "Leave this run?"
for _, s in
	{
		defenceWave,
		defenceGo,
		defenceNext,
		defencePace,
		defenceBoss,
		defenceBanner,
		defenceTutor,
		defencePlace,
		defenceQuit,
		defenceQuitAsk,
	}
do
	s.overlay, s.group, s.defence = true, "front", true
end
-- The placement tray (#1611): the bottom row of equipped critter cards over a pad, with the
-- Place / Cancel chips on touch. A front overlay over the thumb zone while placing.
local defenceTray = slot(0.62, 0.17, 0.5, 0.985, 0.5, 1, 14) -- icon + cost cards; 0.62w clears the thumbstick and jump keep boxes
defenceTray.text[2], defenceTray.overlay, defenceTray.group = 1, true, "front"
-- The run-start map vote (#1893 L5): a bottom sheet over the tray spot while the lobby
-- picks the board — three tiles with live counts, clear of the centre box.
local defenceVote = slot(0.96, 0.23, 0.5, 0.985, 0.5, 1, 20) -- "Vote the board · 0:12"
defenceVote.overlay, defenceVote.group, defenceVote.defence = true, "front", true
-- The tower sheet (#1812): bottom-anchored over the tray spot, hugging its rows; a tap
-- on a placed stand opens it, a sell or despawn slides it back down.
local defenceUpgrade = slot(0.56, 0.34, 0.5, 0.985, 0.5, 1, 30) -- "DPS 23.1 → 25.2 · Range 20 → 20"
defenceUpgrade.overlay, defenceUpgrade.group, defenceUpgrade.defence = true, "front", true
-- Minigame sessions (#1756 C2): the Go reply toast under the notice line, the result card
-- mid-screen, and the generic tutorial hint pill. Front overlays: one session at a time.
-- The reply pill is wide (0.8), so the longest line fits one row: a 0.5-wide pill
-- truncated "Closed right now · Opens in 3:12" to "Closed..." on a 390 px phone (12-28 capture).
local mgReply = slot(0.8, 0.07, 0.5, 0.29, 0.5, 0, 30) -- "Opens in 3:12" (the closed tail drops)
local mgResult = slot(0.7, 0.8, 0.5, 0.5, 0.5, 0.5, 24) -- "NEW BEST 12,480" + stars + rewards
mgResult.text[2] = 6
local mgTutor = slot(0.44, 0.075, 0.5, 0.68, 0.5, 0, 36) -- centred, clear of both thumb zones
-- Sky Race's tutor pill (#1902 R15): a slim dark one-liner under the minimap,
-- max 0.32 of the width — 13 chars is what a phone's 14 px floor fits there.
local raceTutor = slot(0.32, 0.06, 0.02, 0.085, 0, 0, 13) -- "Steer to ring"
-- Starfall Catch (#1756 S3): the in-round HUD strip across the top — score + caught left,
-- chain + multiplier mid, timer + stunned right. Front overlay: one session at a time.
local mgCatch = slot(0.96, 0.14, 0.5, 0.03, 0.5, 0, 30) -- "12,480 ★ 34 · Chain 12 ×2.5 0:45"
-- Ring Rush's strip (#1815 G3): a centre clock chip over "Ring 20/20" plus a combo chip.
local mgRing = slot(0.56, 0.14, 0.5, 0.03, 0.5, 0, 24) -- "0:12.4 · Ring 20/20 ×99"
-- Tangle Duels (#1827 T3): the invite card mid-screen (name + tier + Accept/No thanks).
local mgInvite = slot(0.6, 0.3, 0.5, 0.5, 0.5, 0.5, 26) -- "Sky Ace wants to duel"
mgInvite.text[2] = 3
local mgTangle = slot(0.94, 0.2, 0.5, 0.74, 0.5, 0.5, 24) -- "You win 2–1 · +18 · Silk"
for _, s in { mgReply, mgResult, mgTutor, mgCatch, mgRing, mgInvite, mgTangle, raceTutor } do
	s.overlay, s.group = true, "front"
end
-- Patchwork Climb (#1756 O4): the in-run edge HUD — the stage name, Falls chip and live
-- stars top-left under the balances, the run clock over its par marker top-right beside
-- the action stack, and the checkpoint pips in a top-centre strip. Front overlays: they
-- draw only while a run is on, clear of the jump button and thumbstick.
local obbyStage = slot(0.3, 0.115, 0.02, 0.19, 0, 0, 14) -- "Tower floor 12" + "Falls 3"
obbyStage.text[2] = 2
local obbyTimer = slot(0.3, 0.115, 0.98, 0.107, 1, 0, 12) -- "1:23.4" + "par 1:30"
obbyTimer.text[2] = 2
local obbyPips = slot(0.5, 0.06, 0.5, 0.025, 0.5, 0, 10) -- the 10 checkpoint pips
local obbyToast = slot(0.3, 0.06, 0.5, 0.1, 0.5, 0, 12) -- "Stage 21/21" under the pips
for _, s in { obbyStage, obbyTimer, obbyPips, obbyToast } do
	s.overlay, s.group, s.obby = true, "front", true
end
-- The welcome-back card (#1187): a paper panel mid-screen on join; claiming closes it.
local welcome = slot(0.7, 0.8, 0.5, 0.5, 0.5, 0.5, 24) -- "Double Breeze doubles it"
welcome.text[2], welcome.overlay, welcome.group = 6, true, "front"
-- The AFK island's own HUD (#972): only ever drawn in the AFK place, so every element is a
-- front overlay — it may share rows the main HUD's slots measure against.
-- The #1190 paper row along the top: Back in the corner, the visit timer, the rate chip.
local afkNotice = slot(0.92, 0.06, 0.5, 0.19, 0.5, 0, 34) -- "While you were away: +14.4K Breeze"
local afkClock = slot(0.26, 0.15, 0.5, 0.02, 0.5, 0, 8) -- clock medallion + "1:02:03"
local afkRate = slot(0.3, 0.15, 0.98, 0.02, 1, 0, 10) -- breeze medallion + "+999.9K/min"
local afkBack = slot(0.18, 0.15, 0.02, 0.02, 0, 0, 4) -- arrow-home medallion + "Back"
afkBack.tap = true
local afkChest = tap(0.2, 0.15, 0.185, 0.4, 7) -- "Chest 4\n+1.2K" — a stepped row of four
local afkSpin = tap(0.34, 0.15, 0.5, 0.78, 13) -- "Spin in 59:59"
local afkStay = tap(0.3, 0.15, 0.5, 0.57, 12) -- "Tap to stay!"
afkChest.text[2], afkChest.step, afkChest.count = 2, { 0.21, 0 }, 4
for _, s in { afkNotice, afkClock, afkRate, afkChest, afkSpin, afkStay, afkBack } do
	s.overlay, s.group, s.afk = true, "front", true
end

-- The dune place's own HUD (#1017): only drawn there, so front overlays like the AFK island's.
-- Paper chips across the top (#1164): the Spice counter top-left as the hub's are, the Wurm's
-- timer / HP chip under it, then the notice; Back sits small in the corner below them.
local duneBar = slot(0.48, 0.075, 0.02, 0.02, 0, 0, 16) -- "🌶️ 123.4K Spice"
local duneBoss = slot(0.8, 0.075, 0.5, 0.11, 0.5, 0, 28) -- "Mega-Wurm! 108/108 HP · 2:59"
local duneWarn = slot(0.3, 0.07, 0.5, 0.19, 0.5, 0, 22) -- "BREACH! 2s" under the boss bar
local duneNotice = slot(0.92, 0.065, 0.5, 0.2, 0.5, 0, 34) -- "The Mega-Wurm is beaten! +4.5K Spice"
-- Back is a small corner chip under the Spice counter (#1164); Shop and Quests are the hub's
-- menu tiles, one column on the left edge below it (menu()'s size and pitch, shifted down).
local duneBack = tap(0.18, 0.145, 0.11, 0.25, 11) -- "⬅ Kite Rush"
local duneShop = tap(0.102, 0.18, 0.07, 0.45, 8) -- "🛒 Shop"
local duneQuests = tap(0.102, 0.18, 0.07, 0.645, 8) -- "📜 Quests"
local duneCard = slot(0.94, 0.8, 0.5, 0.52, 0.5, 0.5, 30) -- over a dim backdrop; rows scroll
local duneTrain = tap(0.3, 0.16, 0.5, 0.98, 8) -- "🌪️ Train"
-- The dune's compass strip (#1200) top-right beside the Spice counter: its thermals and mesa
-- chests ride the tape on every device.
local duneCompass = slot(0.46, 0.075, 0.98, 0.02, 1, 0, 10) -- the tape + "1.2K studs"
for _, s in
	{
		duneBar,
		duneNotice,
		duneBoss,
		duneWarn,
		duneBack,
		duneTrain,
		duneQuests,
		duneShop,
		duneCard,
		duneCompass,
	}
do
	s.overlay, s.group, s.dune = true, "front", true
end

-- Balances: a 2x2 grid of pills as wide as the level bar above it, two rows of one pill each
-- side ("1.6K Static").
local bar = slot(0.45, 0.065, 0.02, 0.107, 0, 0, 14)
-- One notice at a time, under Journey and beside the pills: two wrapped lines, as tall as them.
local notice = slot(0.27, 0.118, 0.8, 0.107, 1, 0, 14)
notice.text[2] = 2
-- Event chips (#1188): Rush, Gust Hour and the boost timers, a stack under the menu tiles on the
-- left, clear of the thumbstick, Train and the jump button (Persia, 12-27: the Rush chip sat
-- over the jump button beside Train). A front overlay like the toast: up only while
-- a boost or event runs (or starts within 5 min), it may sit over the hint and goal lines' ends.
local chips = slot(0.235, 0.057, 0.02, 0.585, 0, 0, 20) -- icon + "Breeze x2" + "1:02:03"
chips.step, chips.count, chips.overlay, chips.group = { 0, 0.06 }, 2, true, "front"
-- No HUD minimap or compass strip in the simulator (Persia, 12-26: clutter); the dune place
-- passes its own duneCompass slot to client/MiniMapHud.

return {
	bar = bar,
	journey = slot(0.4, 0.06, 0.78, 0.02, 0.5, 0, 17), -- "Windy Cliffs 72%"
	level = slot(0.45, 0.07, 0.02, 0.02, 0, 0, 12), -- "Lv 12 ★3 45%": top, wide; taller for the bow tail under the text (#852)
	-- One at a time: reveal, rare pulls, spin, away, daily, Gust Hour. A short pill, not a
	-- full-width bar, so it leaves the middle of the screen to the character.
	notice = notice,
	chips = chips,
	hint = slot(0.5, 0.058, 0.5, 0.227, 0.5, 0, 40), -- OnboardingHint: between the two tile columns
	-- The AFK Cloud banner (#888): while the server flags OnAfk, a centred pill low in the
	-- middle counts down to the next gift and shows the banked pot — narrower than a line,
	-- so it clears the menu rail and the jump button, and the world centre stays clear (#1206).
	afkBanner = slot(0.48, 0.06, 0.5, 0.62, 0.5, 0, 22), -- "AFK +1.2K · gift 14:59"
	goals = goals,
	shopButton = menu(1),
	petsButton = menu(2),
	sessionButton = menu(3),
	perksButton = menu(4),
	actionStack = actionStack, -- Friends, Rebirth, Quests and Journey (#1206)
	panel = panel,
	sheet = sheet,
	unlock = unlock,
	zoneCard = zoneCard,
	zoneArrival = zoneArrival,
	rushBoard = rushBoard,
	raceLine = raceLine,
	toast = toast,
	pullBanner = pullBanner,
	tangleBar = tangleBar,
	tangleCount = tangleCount,
	raidBoss = raidBoss,
	raidCard = raidCard,
	levelUp = levelUp,
	achievement = achievement,
	diveMeter = diveMeter,
	diveFlare = diveFlare,
	diveCard = diveCard,
	diveBand = diveBand,
	diveCombo = diveCombo,
	diveReplay = diveReplay,
	raceCount = raceCount,
	raceCard = raceCard,
	raceAlerts = raceAlerts,
	raceLobby = raceLobby,
	raceMinimap = raceMinimap,
	defenceWave = defenceWave,
	defenceGo = defenceGo,
	defenceTray = defenceTray,
	defenceVote = defenceVote,
	defenceNext = defenceNext,
	defencePace = defencePace,
	defenceBoss = defenceBoss,
	defenceBanner = defenceBanner,
	stormBar = stormBar,
	defenceTutor = defenceTutor,
	defencePlace = defencePlace,
	defenceQuit = defenceQuit,
	defenceQuitAsk = defenceQuitAsk,
	defenceUpgrade = defenceUpgrade,
	mgReply = mgReply,
	mgResult = mgResult,
	mgCatch = mgCatch,
	mgTutor = mgTutor,
	raceTutor = raceTutor,
	mgRing = mgRing,
	mgInvite = mgInvite,
	mgTangle = mgTangle,
	obbyStage = obbyStage,
	obbyTimer = obbyTimer,
	obbyPips = obbyPips,
	obbyToast = obbyToast,
	welcome = welcome,
	-- Train: the bottom centre (Persia, 12-27).
	train = train,
	afkNotice = afkNotice,
	afkClock = afkClock,
	afkRate = afkRate,
	afkChest = afkChest,
	afkSpin = afkSpin,
	afkStay = afkStay,
	afkBack = afkBack,
	duneBar = duneBar,
	duneNotice = duneNotice,
	duneBoss = duneBoss,
	duneWarn = duneWarn,
	duneBack = duneBack,
	duneQuests = duneQuests,
	duneShop = duneShop,
	duneCard = duneCard,
	duneTrain = duneTrain,
	duneCompass = duneCompass,
}
