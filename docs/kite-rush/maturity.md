# Kite Rush: maturity and compliance answers (#1566)

Answers for Persia's **Maturity & Compliance questionnaire** on the Kite Rush experience
(Creator Hub, Experience → Audience → Maturity & Compliance). Filling the form in is Persia's
step. The answers below come from an audit of the game as it is on `main` (spec, Localization,
template code, meshes). Match each answer to the form's current wording. Where the form asks
something not covered here, answer it conservatively (the milder-sounding option only when
the evidence below supports it).

**Expected label: Minimal.** The game's only conflict is cartoon, co-op and bloodless.
Nobody is hurt, and nothing is ever shown being harmed. If the form treats the hourly raid and
the Mega-Wurm eruptions as *repeated* mild violence, the label can come out **Mild**, which
is also fine for the beta.

## Content questions

| Topic | Suggested answer | Evidence |
| --- | --- | --- |
| Violence | Unrealistic, mild, occasional | **Iron Sovereign raid** (`server/Raid.luau`): the server taps glowing *energy shields* down together. The "win" unmasks him (the prize is a saucepan hat). **Mega-Wurm** (`server/Wurm.luau`, `client/WurmView.luau`): a googly-eyed sand-wurm. Gliders "hit" it by flying through rings round its head; it flinches, then burrows or is "beaten". Co-op only, with no damage board, no weapons used on players and no player-vs-player harm. **Tangle duels** are a timing game that nobody loses (`shared/TangleDuel.luau`). Item names like "Lightning Hammer" are kites, not weapons. |
| Blood and gore | None | No blood, wounds, death animations or remains anywhere. The code never changes Humanoid health. |
| Crude humour | None to mild | Absurd food and grandma humour: Spaghetti Reef, Meatball Egg, Planet Grandma, "Unhinged Egg", "The Brainrot Core". No bodily-function, toilet or insult humour in game text. The `comedy:` skit brief (sunburn, tumbling) is for short clips only and never ships. |
| Fear | None to mild | Storms (MEGA HURRICANE lifts everyone 120 studs for 45 s of bonus Breeze), a black hole and a void zone (bouncy-castle themed), the Wurm tremor ("Off the sand!", a 2 s slow), camera shake in two cutscenes, and the pet name "Reheat Revenant". No jump scares, horror or dark imagery. |
| Romance / sexual content | None | — |
| Strong language | None | Game strings come from the spec and string tables (`HardcodedUi.spec`). There are no swear words. |
| Alcohol, drugs, tobacco | None | — |
| Gambling | No real-money gambling | Eggs and a prize wheel give random in-game rewards. Odds are shown before every roll, paid rolls are PolicyService-gated (below), and nothing pays out Robux or anything of real-world value. One wheel wedge is named "Jackpot": rename it if the form treats casino words as simulated gambling. |
| Social hangout / free-form creation | No | It's a progression simulator. The kite Workshop builds from preset parts. There is no free building, no drawing and no free text shown to others. |
| Political / religious / real-world events | None | — |

## Compliance (what the game does, for the form's policy section)

- **Paid random items: yes, and PolicyService-gated.** Robux sells Gems (Gem Pack), Static (Static Pack) and Extra Spin.
  - The Heroic Critter Egg costs Static. Players with `ArePaidRandomItemsRestricted` can't hatch it (`server/CritterEgg.luau`).
  - A bought Extra Spin pays a fixed wedge worth at least the wheel's average to restricted players, and its buy button is hidden from them (#1594).
  - Odds are shown in percent before every roll: the egg odds card and the wheel's wedges.
  - Breeze eggs, the Dune egg (Spice), fuse and enchant (Shards) cost currencies that are never sold, so they aren't paid random items.
  - `tests/OddsGate.spec.luau` and `tests/Compliance.spec.luau` keep all of this true.
- **Paid item trading: yes, gated.** Static-bought Tempest critters trade only between players whose `IsPaidItemTradingAllowed` is true (#1599). Earned pets trade freely. Trades are pet-for-pet, with no Robux or currency changing hands.
- **Player text:** the only typed text is the Codes box, filtered through `Text.forUser` (TextService) before use (`TextGate.spec`). Nothing a player types is shown to anyone else.
- **Ads:** none. There are no ads, no external links and no off-platform asks (`Compliance.spec`). The only ask is the on-platform "join the group" reward (25 Gems, Codes panel). Any future ad must check PolicyService `AreAdsAllowed`.
- **Purchases:** only the existing products and passes in `games/kite-rush/spec.yaml`; no lane creates any. With none on sale, the store, its hero and the Extra Spin all disappear (`Compliance.spec`). The two pending items (Skip the Wait, Triple Egg Open: id 0) show as **"Soon"** and never prompt. Say if you'd rather they hide until they exist.

## For Persia to decide before launch

1. **"Hot Pocket Egg"** (The Microwave Nebula) uses a real food brand. Rename it to keep the game original and clear of trademarks; it's a spec change for the #1564 economy lane.
2. **The Dune event** (spice, sand-wurm, Thopter-Wing, "Awakening") and the **Tempest** heroes (Captain Caw, Iron Pug, Web Spider, Lightning Hammer) are parody-close to famous franchises. Each name is generic, but the sets together read as homage. Consider renaming a couple per set.
3. **The "Jackpot" wedge:** keep it or rename it (see Gambling).
4. **The "Soon" cards** for the two pending items: keep them or hide them.
