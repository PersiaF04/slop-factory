# Kite Rush client modules (#1756 split)

`templates/simulator/src/client/init.client.luau` holds every minigame's client block, so
about twenty parallel lanes collide in it. The split moves one block at a time into its own
module with `mount(env)`, until init is a thin mount list. Each split PR is a pure move
(behaviour identical) and lowers the line cap in `tests/ClientSplit.spec.luau`, which may
only go down.

## The `env` contract

`Module.mount(env)` receives init's `env` table. Blocks read what they share from it, never
from init's locals. What `env` carries today (set in init):

| Field | What |
| --- | --- |
| `rbx` | Roblox constructors (`Instance`, `UDim2`, `Color3`, `Vector3`, `CFrame`, `Enum`, ...) |
| `theme`, `motion`, `layers`, `tweens`, `reducedMotion` | the #1132/#1133 UI contract: palette theme, Motion gate, layers |
| `camera`, `fx`, `kite`, `kiteFade` | the one camera owner, FxPool, the kite tug, kite fades |
| `menus(shown)` | hides the menu icons (minigames) |
| late-set handles | `comboMeter`, `coinFly`, `levelUp`, `stack`, `access`, `critters`, `openCritters`, `zoneHud`, ... |

The split adds these as blocks move (each in the PR that first needs it, set right after the
local it mirrors):

| Field | init local | First needed by |
| --- | --- | --- |
| `remotes` | `remotes` (ReplicatedStorage.Remotes) | every view |
| `player` | `player` (LocalPlayer) | every view |
| `config`, `rules` | `Config`, `Rules` | every view |
| `gui` | `gui` (the HUD layer's Stage box) | HUD views |
| `palette` | `palette` (the spec's hex palette) | RingsView |
| `make`, `button` | the slot-placing builders | HUD views |
| `note` | the toast queue `note(kind, text, hue, secs)` | TangleView, GustView |
| `shade` | the dark panel colour | TangleView |
| `trainButton` | the Train button | GustView |
| `hue` | `HUE`, the menu colour families | GustView |
| `settings()` | the live Accessibility settings (a sync replaces the table) | GustView |
| `sfx` | `sfx`, the sound cues | WelcomeView |
| `pills` | `pills`, the currency pills by name | WelcomeView |
| `list`, `section`, `heading`, `infoRow`, `paint`, `button` | the panel kit builders | WorkshopView |
| `roots`, `shopBody` | `roots` (one open card at a time), `shop` (the Shop's list) | WorkshopView |

## Block map (main at 7c82e5e, 4725 lines)

| Lines | Block | Owner module |
| --- | --- | --- |
| 1-48 | services and requires | init |
| 49-108 | orientation, KiteWorld, AFK and dune place routing | init |
| 109-153 | layers, gui, style, palette, settings, Motion | init (env core) |
| 154-172 | space-island sky | SpaceSky (exists) |
| 174-273 | the `env` table | init |
| 274-317 | world mounts (motes, sway, glow, zone titles, nameplates, pose, ink) | init (mount lines) |
| 318-457 | kite skin, HUE, Settings card and its rows, sfx, menu sways | SettingsView |
| 458-591 | `make` / `button` builders | ui/Build |
| 592-623 | right-hand action stack | StackView |
| 624-970 | `dress`, panels, `list`, `itemRow`, `price`, `section`, `infoRow`, `tile`, `grid` | ui/PanelKit |
| 971-1028 | Shop, Critters, Perks, Codes and Minigames cards | ShopView |
| 1029-1138 | currency pills, `refreshBar` | PillsView |
| 1139-1180 | perk tree, Train, tap wind, charge ring, jump skin | TrainView |
| 1181-1256 | Gust Riding: hold-to-pull and gust ribbons | GustView (moved) |
| 1257-1321 | Sky Rings trail | RingsView (moved) |
| 1322-1346 | Shop button and its badge | ShopView |
| 1347-1441 | Journey bar and zone route | JourneyView |
| 1442-1733 | level bar and Kite Road | LevelView |
| 1734-1807 | momentum chit, rebirth count | TrainView |
| 1808-1985 | eggs, shop rows, zone gates, pass rows, event kites | ShopView |
| 1986-2067 | Rebirth card | RebirthView |
| 2068-2127 | level-up celebration | LevelView |
| 2128-2204 | `refreshUpgrade` | ShopView |
| 2205-2293 | zone unlock pop-up, funny fail | ZoneUnlockView |
| 2294-2510 | Critters panel, trade, inventory tools | PetsView (ui/CritterEquip exists) |
| 2511-2567 | toasts (`note`) | NoticeView |
| 2568-2636 | AFK Cloud banner, friends chip | AfkBannerView |
| 2637-2754 | hatch reveal | HatchView |
| 2755-2943 | goal rail | GoalRailView |
| 2944-3158 | Daily card and spin wheel | SpinView |
| 3159-3221 | quests and the notice board | QuestView |
| 3222-3338 | Sky Journey card (its zone-map opener: MapView, moved) | JourneyCardView |
| 3339-3386 | DEV overlay, trade ask | DevView |
| 3387-3447 | egg odds cards | OddsView |
| 3448-3466 | leaderboards | LeaderboardView |
| 3467-3555 | Critter Index book | IndexView |
| 3556-3646 | enchant altar | EnchantView |
| 3647-3744 | fuse machine | FuseView |
| 3745-3859 | Breeze Rush column and winner aura | ui/RushBoard (pop-up moved) |
| 3860-3897 | Gust Perfect burst | GustView (moved) |
| 3898-3917 | Gust Catch and piñata notice pills | NoticePillView |
| 3918-4058 | raid feed, weekend event, boost chips, the notice-pill loop | NoticePillView |
| 4059-4158 | welcome-back card | WelcomeView (moved) |
| 4159-4268 | top-bar cues, Daily card | TopbarView |
| 4269-4321 | settings button dress, left column | init |
| 4322-4386 | Workshop | WorkshopView (moved) |
| 4387-4514 | panel fx, PadNav, Notify Me, titles, top bar, PlazaHide, menu keys | TopbarView |
| 4515-4524 | Starfall Catch | StarfallMount (exists) |
| 4526 | Kite Race | RaceMount (exists; mounts RaceView, RaceFly, RaceRigs, RaceCourse, RaceTutor) |
| 4540-4549 | Patchwork Climb | ObbyView (moved) |
| 4551-4637 | Tangle duel bar | TangleView (moved) |
| 4639-4649 | Kite Dive | ui/DiveMount (exists) |
| 4651-4654 | Critter Defence | DefenceView (exists) |
| 4656-4711 | onboarding hint, tour, goal hints | TourView |
| 4712-4725 | cutscenes, `layers.mount` | init |

## Order

Tangle, Race, the notice pills, Gust, Rings, then the big systems (Shop, Pets, Level,
Settings, Spin, Quests, ...). Big blocks go in several PRs of at most 200 changed lines,
helpers first. Specs that grep init for a block's string move to grep the new module.
