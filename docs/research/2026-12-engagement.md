# What makes Roblox games compulsively playable: retention and session-length research for Slop Factory

*Compiled 2026-12-25. Scope: retention (D1/D7/D30), session length and return behaviour for original Roblox games across these genres: simulator, tycoon, obby, collector, grow, raise, tame, RNG, tower defence, RPG and anime fighter. Monetisation is out of scope except where the guardrails touch it.*

**How to read the evidence.** Each rule and claim carries an evidence tag:

- **[E]**: a controlled experiment or a large measured dataset supports it.
- **[P]**: a Roblox platform rule or regulation, so it is binding or close to binding.
- **[H]**: a design hypothesis drawn from practice. Treat it as a default to A/B test with Roblox Experiments, not as a law.

The research has one main lesson: most "psychology of addiction" folklore (30% near-misses, 85% win rate, "variable rewards always win") is much weaker than claimed. The strongest levers are fast first value, visible progress, forgiving return loops and co-play.

---

## Part 1: The 15 most actionable design rules

| # | Rule (measurable) | Why | Tag |
|---|---|---|---|
| 1 | **First reward ≤ 10 s after spawn; first purchase/upgrade ≤ 30 s; core loop fully demonstrated ≤ 60 s.** | Roblox Discovery treats first-play bounce in **< 60 s** and **61–180 s** as a top negative signal. GameAnalytics: D1 "is usually won in the first two minutes". | [P]+[E] |
| 2 | **< 25 % of new players leave before 180 s** (first-play bounce, 0–180 s combined). | This is the same Discovery signal. It is the most fixable point in the funnel. | [P]/[H] threshold |
| 3 | **Next meaningful unlock ≤ 90 s away throughout minutes 0–10, and ≤ 3 min away through minute 30.** "Meaningful" means it changes rate, look or options, not just +1 %. | Goal-gradient effect: visible nearness speeds effort (Kivetz 2006: 12.7 vs 15.6 days). It also keeps players past the bounce windows. | [E] mechanism, [H] numbers |
| 4 | **Every session ends with a visible next goal plus an ETA** ("Next egg tier in 6 min / garden full in 8 h"). The ETA must be accurate to within ±20 % of the simulated value. | Interrupted tasks are resumed about 67 % of the time (Ovsiankina effect). The *memory* version of the Zeigarnik effect does **not** replicate (ratio 0.99). So the goal must be shown, not left for the player to remember. | [E] |
| 5 | **Endowed progress: the first collection book / quest bar / battle path starts at 10–20 % complete.** | Nunes & Drèze 2006: redemption **34 % vs 19 %** with 2 free stamps. Kivetz 2006: **~19 % faster** completion. | [E] |
| 6 | **Collections show "N / M" with the closest incomplete set highlighted; ≥ 1 set completable in session 1.** | Incompleteness salience raised complete-set choice from 46.4 % to 65.6 % (2022). The "one-away" effect makes nearly-complete sets very motivating. | [E] |
| 7 | **Time-to-next-purchase grows like a sawtooth, never a smooth climb. Cost growth factor per copy is 1.07–1.15. No simulated "dead gap" (no meaningful decision) longer than 5 min before the first rebirth, or longer than 15 min afterwards.** | Pecorella (Kongregate): 1.07^50 ≈ 29 but 1.15^50 ≈ 1,083. Small exponents decide whether the game hits a wall. | [E] maths, [H] gaps |
| 8 | **First rebirth/prestige is available at 20–40 min of active play. The rebuild to the pre-reset position takes ≤ 33 % of the time the first run took. The rebirth UI shows the reward before the player confirms.** | Prestige is a pacing tool. Players must see why resetting pays off. There is no evidence-backed universal timing, so test early/late variants. | [H] |
| 9 | **Median simulated session in the first week is 12–20 min** (Roblox p75 is 12.0 min and p95 is 16.6 min for games over 1M MAU). AFK time beyond 60 min/day is **not** designed for. | GameAnalytics 2026 Roblox report. Discovery caps playtime credit at **60 min per user per game per day**. | [E]+[P] |
| 10 | **Daily reward is a 7-day path with escalating rewards and a desirable day-7 item. Missing a day pauses the path, it never resets it. Give 1–2 free streak freezes, and never show a "streak lost" screen.** | MPL 7-day journey: **+12.7 % D7** (relative). Duolingo: 2 freezes gave **+0.38 % DAU**, and 3 freezes were no better than 2. Highlighting a broken streak cut re-engagement from **60.9 % to 45.2 %**. | [E] |
| 11 | **Offline/AFK progress cap ≥ 8 h at the start (it covers a school day or a night's sleep), upgradable to 24 h. The cap is shown on the exit screen.** | Published caps are 2 h, 8 h and 24 h. Short caps punish real life and run against EU minors guidance on excessive-use features. | [H]+[P] |
| 12 | **The first co-play moment comes ≤ 5 min into the session** (shared server goal, invite prompt or gift). **Co-op actions give every participant ≥ 1.25× rewards**, and solo play is never penalised. | Roblox: co-play sessions last **1.9×** longer than solo (Mar 2025). Players who co-play engage **1.5–2×** more (Q2 2025). Social-loop users were **3×** as likely to be retained over 3 months (2021). Intentional co-play days are a Discovery signal. Selection bias applies. | [E] assoc. + [P] |
| 13 | **Weekly content beat on a fixed day/time** (a small update or event every 7 days, a major update every 4–6 weeks). **A server-wide event window happens at least hourly** (weather, boss, lucky hour) and lasts 3–10 min. | Grow a Garden's weekly updates: peak went **16.4M to 21.3M** week over week (Jun 2025). PS99 ran 60 weekly updates, then moved to biweekly for team sustainability. Updates trigger Discovery's "explore" phase. | [E] assoc. + [H] |
| 14 | **No paid randomness for minors. Free RNG odds are shown in-game. Every paid-random path checks `PolicyService.ArePaidRandomItemsRestricted` server-side.** | Roblox policy since 2019, clarified May 2026. Restricted in the UK (under 18), Australia (all users) and Brazil (under 18, since Mar 2026). FTC/Genshin: **$20M** (Jan 2025). | [P] |
| 15 | **No false urgency or guilt.** Timers must be real, and no countdown ever leads to a purchase. At most **1 Experience Notification per user per day**, sent only on a real event (crop ready, friend gift). Notification opt-in never gates rewards. A natural stopping point appears at least every 20 min. | Roblox notification rules (1/day, 13+ opt-in, no dark patterns). ICO Children's Code standard 13 (nudges). EU DSA Art. 28 guidelines (Jul 2025) recommend turning streaks and excessive-use notifications off by default for minors. | [P] |

**Targets to grade each game against** (GameAnalytics 2026 Roblox report, games over 1M MAU, Aug 2025–Jul 2026):

| Metric | p25 | Median | p75 | p90 | p99 | Factory target |
|---|---|---|---|---|---|---|
| D1 | 8.4 % | 10.3 % | 12.9 % | 15.9 % | 22.2 % | **≥ 13 %** (ship), ≥ 16 % (scale) |
| D7 | 1.0 % | 1.6 % | n/a | n/a | 9.1 % | **≥ 3 %** |
| D30 | 0.3 % | 0.5 % | n/a | n/a | 4.7 % | **≥ 1 %** |
| Avg session (min) | 7.3 | 9.8 | 12.0 | 14.7 | 21.1 | **≥ 12** |
| Sessions/player/day | n/a | 1.56 | 2.07 | 3.22 | 8.30 | **≥ 2.0** |

Note: this sample covers large games only, so it will not match the Roblox-wide median. Vendor claims like BLOXG's "simulator D1 32 %" are not methodologically verifiable, so I have not used them as targets.

---

## Part 2: Findings by topic

### 1. The science: what the research actually shows

| Mechanism | Best evidence | Strength |
|---|---|---|
| **Variable vs fixed ratio rewards** | In a 210-player serious game, VR rewards beat FR on average. **Player-centred** scheduling (matching the reward to each player's preference) also raised enjoyment, duration and intent to replay. Dopamine encodes *reward prediction error*, not pleasure (Hollerman & Schultz 1998). In rats, random schedules raised responding but mostly did **not** produce addiction-like effects (2019). | Basic learning principle is solid. There is **no portable "VR multiplier"** for games. |
| **Near-miss** | Kassinove & Schare 2001 (n=180): extinction responses were **5.88 / 10.26 / 6.66** at 15 / 30 / 45 % near-miss rates. Reid's 1986 replications were **not significant**, and later replications are mixed. One study found the best density at 66 %. Clark 2009 fMRI: near-misses activate win circuitry and raise the desire to play, even though players rate them as unpleasant. | **Weak/mixed.** "30 % near-misses" is study-specific folklore. Engineered near-misses on *independent* random draws are also exactly what regulators call gambling-like, so avoid them for kids. |
| **Zeigarnik / unfinished goals** | Ghibellini & Meier 2025 meta-analysis (38 publications): memory advantage for interrupted tasks ≈ **0.99** (none). *Resumption* (Ovsiankina) ≈ **67 %**. | The memory claim **does not replicate**. The urge to resume an unfinished task is real, so show the unfinished goal instead of relying on the player to remember it. |
| **Goal gradient / endowed progress** | Kivetz, Urminsky & Zheng 2006 (n=108): **15.6 → 12.7 days** to complete, with purchases accelerating near the goal. Nunes & Drèze 2006: **34 % vs 19 %** completion. | **Strong** field experiments, though outside games. |
| **Flow / difficulty** | VR study: d = 0.52–0.60 for enjoyment in matched/easy vs too-hard conditions. DDA studies (n=50, n=221) found **no significant flow difference**. Wilson 2019's "85 % rule" applies to **machine-learning binary classification**, not to game win rates. | Matching challenge to skill helps. "Too hard" is the clear failure mode. No universal win-rate number exists. |
| **Hooked model** (Eyal 2014) | A useful vocabulary (trigger → action → variable reward → investment). No randomized test of the full loop exists, and the Behavioral Scientist's 2026 appraisal treats it as a framework only. | **Framework only.** |
| **Loss aversion / streaks** | λ = 2.25 (Tversky & Kahneman 1992). A 2024 meta-analysis found **λ = 1.31** (CI 1.10–1.53). Duolingo: 2 freezes gave +0.38 % DAU, a 1-lesson streak rule gave **+3.3 % D14**, a streak wager gave **+14 % D7**, and 7-day streakers were 3.6× likelier to finish (observational). Silverman & Barasch 2022: a highlighted broken streak cut re-engagement **60.9 % → 45.2 %**. | Streaks work, but the *break* is an exit point. Design for forgiveness. |
| **Endowment / collection** | Kahneman, Knetsch & Thaler 1990: people demand more to give up an item they own than they would pay to get it. "One-away" effect (Ruan et al. 2023). Incompleteness salience: 46.4 % → 65.6 % complete-set choice. | Moderate, context-dependent. |
| **Social proof** | Muchnik et al. 2013 (randomized): one fake up-vote → **+32 %** chance of a further up-vote and **+25 %** final rating. The Division (Canossa 2019, n=16,742): joining an influencer's community → **1.78 → 2.21 h/day (+24 %)**, and group play 41 % → 59 % (not randomized). | Strong in ratings settings, plausible in games. |

Sources:
- Player-centred reward scheduling, IJSG 2014: https://journal.seriousgamessociety.org/index.php/IJSG/article/view/47
- Near-miss review, 2019/2020: https://pmc.ncbi.nlm.nih.gov/articles/PMC7214505
- Kassinove & Schare 2001: https://psycnet.apa.org/record/2001-06707-010
- Clark et al., Neuron 2009: https://www.cell.com/neuron/fulltext/S0896-6273(09)00037-3
- Ghibellini & Meier, 2025: https://www.nature.com/articles/s41599-025-05000-w
- Kivetz, Urminsky & Zheng, JMR 2006: https://home.uchicago.edu/ourminsky/Goal-Gradient_Illusionary_Goal_Progress.pdf
- Nunes & Drèze, JCR 2006: https://academic.oup.com/jcr/article/32/4/504/1787425
- Wilson et al., Nat Comms 2019: https://www.nature.com/articles/s41467-019-12552-4
- DDA, JMIR Serious Games 2021: https://games.jmir.org/2021/2/e25771
- DDA, Acta Ludologica 2022: https://actaludologica.com/wp-content/uploads/2022/06/AL_2022-5-1_Study-1_Robb-Zhang.pdf
- VR flow, 2023: https://www.sciencedirect.com/science/article/pii/S0001691822003274
- Hooked evidence appraisal, 2026: https://www.thebehavioralscientist.com/book-reviews/hooked/evidence
- Hollerman & Schultz 1998: https://www.nature.com/articles/nn0898_304
- Rat slot schedules, 2019: https://link.springer.com/article/10.1007/s10899-019-09852-1
- Adolescent reward elements, 2023: https://www.tandfonline.com/doi/full/10.1080/15213269.2023.2242260
- Loss-aversion meta-analysis, 2024: https://www.sciencedirect.com/science/article/pii/S0167487024000485
- Duolingo streak/freezes, 2022: https://blog.duolingo.com/how-duolingo-streak-builds-habit/
- Duolingo, 2020: https://blog.duolingo.com/improving-the-streak
- Duolingo, 2017: https://blog.duolingo.com/how-streaks-keep-duolingo-learners-committed-to-their-language-goals
- Silverman & Barasch, JCR 2022/23: https://academic.oup.com/jcr/article-abstract/49/6/1095/6623414
- Kahneman, Knetsch & Thaler 1990: https://www.journals.uchicago.edu/doi/10.1086/261737
- One-away effect, JCR 2023: https://academic.oup.com/jcr/article/50/5/945/7146034
- Incompleteness effect, JAMS 2022: https://link.springer.com/article/10.1007/s11747-021-00835-6
- Muchnik, Aral & Taylor, Science 2013: https://www.science.org/doi/10.1126/science.1240466
- Canossa et al. 2019: https://eprints.whiterose.ac.uk/id/eprint/140484/1/influencers_multiplayer_online.pdf
- WHO on gaming disorder: https://www.who.int/standards/classifications/frequently-asked-questions/gaming-disorder

### 2. Roblox-specific retention

**Benchmarks (2025–2026).**
- GameAnalytics 2026 Roblox report (over 500 titles with ≥ 1M MAU, 4.76B sessions, Aug 2025–Jul 2026):
  - Median D1/D7/D30 is **10.3 / 1.6 / 0.5 %**, and p99 is **22.2 / 9.1 / 4.7 %**.
  - Median session per game is **9.8 min** (p90 14.7, p99 21.1), with **1.56** sessions/player/day.
  - The median player plays **22.4 min/day** across all of Roblox.
  - Its framing: "D1 is FTUE, D7 is progression, D30 is social". Games that keep players at D30 "are usually running live-ops, seasonal events, or systems deep enough".
- Session length by genre (BloxTest, estimated from public counters, Nov 25–Dec 23 2026): **RPG 16.6 min**, simulation **10.2**, obby/platformer **7.1**, all-game median 9.0.
- Credible public per-genre D1/D7/D30 figures do **not exist** for tycoon, RNG, grow, pet collector, tower defence or anime fighter. Use the Creator Analytics **Benchmarks** (same-genre / similar-player percentiles) for each game instead.

**What Discovery rewards** (Roblox Creator Hub, current Dec 2026):
- Most important signals: play-through rate, **first-play bounce < 60 s and 61–180 s**, play days per user in the D1, D2–7 and D8–28 windows, and playtime per user **capped at 60 min/day**.
- Next tier: intentional co-play days, qualified play sessions, spend days and Robux spent.
- History: qualified play-through rate was added in Jul 2024. In 2026 the recommendation window was extended from 7 to **28 days**, which values long-term retention.
- A content update can trigger an "explore" phase of wider distribution.

**Measured Roblox experiments** (Roblox staff, 2026-03-31):
- A free item at the end of an obby level gave **+12.5 % playtime and +5.3 % D1**.
- Tuning difficulty ("block pools") gave **+10 % session time**.
- Replacing a shop with level-based progression gave **+10 % D1**.
- Of more than 1,000 experiments, about 1 in 4 produced a significant playtime lift, averaging about **+5 %**.

**Mechanics top games use:**
- **Incremental number growth and rebirth.** Pet Simulator 99 uses rebirth at stage 100 in one mode, with pets kept. There is no evidence-backed universal rebirth time.
- **AFK/offline progress.** PS99 has an AFK tower-defence event (Jun 2025) and offline garden earnings (Jul 2026). Adopt Me!'s Pet Pen ages up to 4 pets at 8 needs/hour online vs 2/hour offline (Sep 2025).
- **Server and admin events.** Grow a Garden's "admin abuse" events are creator-controlled spectacles. The Admin War on Aug 23 2025 drew **21.1M** CCU, with Steal a Brainrot over 20M at the same time. Grow a Garden's all-time peak was **21.6M** and Steal a Brainrot's was **25M+** (Sep 2025).
- **Update rituals.** PS99 updates arrive on **Saturdays at 11 am CT**. 99 Nights in the Forest held a **45-minute pre-update party** each weekend and peaked at 14M CCU.
- **Caution:** huge peaks do not mean durable retention. Grow a Garden dropped out of the top 10 by Dec 2025, and Steal a Brainrot's monthly visits fell about **30 %** from Aug to Dec 2025 (Newzoo).

Sources:
- GameAnalytics 2026 Roblox report: https://www.gameanalytics.com/reports/2026-roblox-report
- GameAnalytics 2025 Roblox report: http://www.gameanalytics.com/reports/2025-roblox-report
- BloxTest, Dec 2026: http://bloxtest.com/guides/session
- BLOXG, Mar 2026 (low confidence): https://bloxg.com/statistics/roblox-retention-benchmarks
- Roblox Discovery docs: https://create.roblox.com/docs/discovery
- Roblox Benchmarks API: https://create.roblox.com/docs/cloud/guides/analytics/benchmarks
- Roblox Engagement docs: https://create.roblox.com/docs/production/analytics/engagement
- Qualified play-through rate, Jul 2024: https://devforum.roblox.com/t/analytics-recommendations-qualified-play-through-rate-and-similar-experiences-benchmarks/3075185
- Recommendations valuing long-term retention, 2026: https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575
- Roblox experiments post, 2026-03-31: https://devforum.roblox.com/t/running-successful-experiments-insights-from-top-creators/4549276
- 99 Nights in the Forest creator spotlight: https://devforum.roblox.com/t/creator-spotlight-the-story-behind-99-nights-in-the-forest/4036940
- Tubefilter on the Admin War, 2025-08-25: https://www.tubefilter.com/2025/08/25/roblox-grow-garden-steal-brainrot-admin-war-record
- Roblox infrastructure, Jun 2025: https://about.roblox.com/newsroom/2025/06/roblox-infrastructure-supporting-record-breaking-games
- Newzoo top Roblox experiences of 2025: https://newzoo.com/articles/top-roblox-experiences-2025
- PS99 FAQ: http://www.biggames.io/faq/pet-simulator-99
- Adopt Me! Pet Pen, Sep 2025: https://www.playadopt.me/news/pet-pen-and-pet-releaser-features-notes
- RDC 2025 retention playbook talk: https://www.youtube.com/watch?v=YgyfcMfxQcI

### 3. Idle/incremental design maths

**Core formulas** (Pecorella, *The Math of Idle Games*, Kongregate, Part I 2016-10-04, Part II 2016-10-28, Part III 2017-01-12):
- Cost of the next copy: `C(n) = base × g^n`
- Production: `P(n) = n × rate × multipliers`
- Wait for the next purchase: `max(0, C − balance) / income`
- Cost of buying k more copies: `base × g^n × (g^k − 1)/(g − 1)`

**Example values:**
- AdVenture Capitalist uses g = 1.07–1.15 (the lemonade stand starts at $4 with g = 1.07). Cookie Clicker uses g = 1.15.
- Exponential costs eventually beat polynomial income growth. Milestone multipliers (×2 at 25/50/100 owned) and new generators create the sawtooth, so the curve does not become a wall.

**Prestige formulas.** What the formula measures changes player behaviour:
- **Lifetime earnings**, as in AdVenture Capitalist: angels ≈ `150 × sqrt(lifetime / 1e15)`, each worth +2 % (additive). Every run counts.
- **Peak currency**, as in Realm Grinder: the player must break a record.
- **Earnings since reset**, as in Egg, Inc.: gain ∝ `(run / 1e6)^0.14`. This rewards efficient runs.
- With a square-root formula, **4×** the earnings are needed to double the total prestige.
- Reset-timing rule: simulate "reset now" against "continue to milestone, then reset". Pick whichever shortens the time to the next goal, including rebuild time.

**Keeping players for months.** Long-lived idle games run overlapping clocks (minutes / hours / days), add new rules rather than just bigger numbers, and use automation to remove obsolete chores. Examples: Eric Guan's design principles, and the faction and challenge systems in Realm Grinder and Antimatter Dimensions. Benchmarks:
- Kolibri's Idle Miner prototypes reported **63–81 % D1**.
- Kongregate called Realm Grinder's D180 one of its best, without publishing the number.
- The GameAnalytics 2025 mobile median is about **22 % D1** and < 4 % D7.

**Offline caps.** Real examples are 2 h (Egg, Inc. at the start, upgradable), 8 h, 24 h, and uncapped (AdVenture Capitalist). Cookie Clicker uses a reduced rate rather than a hard stop. There is no causal evidence for any one cap, so the factory picks ≥ 8 h for kids (rule 11).

**Simulation workflow:**
1. Build a parameter sheet.
2. Build an event-driven timeline.
3. Track time to the next meaningful upgrade and the longest gap with no decision.
4. Run Monte Carlo over player personas: optimal, casual, distracted, and returning after 3 days.
5. Compare p10/p50/p90 results.
6. Validate against real telemetry.

Machinations supports this flow. For the factory, a small headless Luau or Python simulator per template is enough. Gate CI on rules R07 and R08.

Sources:
- Pecorella Part I: https://www.kongregate.com/pages/the-math-of-idle-games-part-i
- Pecorella Part II: https://www.kongregate.com/en/pages/the-math-of-idle-games-part-ii
- Pecorella Part III: https://www.gamedeveloper.com/design/the-math-of-idle-games-part-iii
- Pecorella, GDC Europe 2016 slides: https://media.gdcvault.com/gdceurope2016/presentations/Pecorella_Anthony_Quest%20for%20Progress.pdf
- Envato Tuts+ on incremental maths: https://code.tutsplus.com/numbers-getting-bigger-the-design-and-math-of-incremental-games--cms-24023a
- Eric Guan, idle game design principles: https://ericguan.substack.com/p/idle-game-design-principles
- Kongregate on why people play for years: https://www.gamedeveloper.com/business/exploring-motivation-why-people-play-games-for-years
- Kolibri Games lessons: https://www.gameanalytics.com/blog/making-a-hit-idle-game-eight-lessons-from-kolibri-games
- GameAnalytics 2025 mobile benchmarks: http://www.gameanalytics.com/reports/2025-mobile-gaming-benchmarks
- Offline earnings: https://onirealms.com/guides/how-offline-earnings-work
- Machinations simulation docs: https://machinations.io/docs/level-progression-6

### 4. Session design

**First 10 minutes.** Adapted from the Parallel synthesis, Apple's onboarding guidance and Deconstructor of Fun (2012). This is a hypothesis script, tightened to fit Roblox's 60 s and 180 s bounce windows:

| Time | Target |
|---|---|
| 0:00–0:10 | First action produces visible currency, sound and particles. No text wall. |
| 0:10–0:30 | First purchase (first pet / plot / dropper / tower). |
| 0:30–1:00 | Passive income visibly ticking. The second purchase changes the rate. |
| 1:00–3:00 | First choice (upgrade vs buy new). First milestone or multiplier. *Survives the 61–180 s bounce window.* |
| 3:00–5:00 | Automation or a "first rare" moment. First social touch (see another player's rare drop, a server event banner). |
| 5:00–7:00 | Reveal a locked zone/tier with a visible requirement and route. First collection set completable. |
| 7:00–9:00 | A short optional quest using the skills learned so far. Explain offline progress and its cap. |
| 9:00–10:00 | Near-term target ≤ 90 s away plus a long-term aspiration (the rebirth teaser). |

- **FTUE length:** Meta suggests 3–5 min for hyper-casual and 5–10 min for casual/midcore. A study of 3 F2P games found about 7 min.
- **Measured uplift examples:**
  - Fixing hidden loading steps gave **+10 % D1** (devtodev, 2017).
  - An economy package moved D1 **37 → 41 %** and D7 **12 → 15.4 %** (Deconstructor of Fun, 2025-08-18).
  - Tutorials help non-expert players more than experts.
- **Measure D1 over all joins**, not only tutorial completers.

**Session-end hook.** Use a truthful ETA tied to the next goal: "egg hatches in 5 min", "garden storage full in 8 h". Never block the exit.

**Mid-game wall.** Detect it in simulation as the longest gap with no meaningful decision (rule 7). Fix it with a new generator tier, a milestone multiplier or a new mechanic, not with grind. GameAnalytics: the D7 drop happens at the post-FTUE "does the fantasy stick" point.

Sources:
- Apple onboarding for games: https://developer.apple.com/app-store/onboarding-for-games
- Meta new-user expectations: https://developers.meta.com/horizon-worlds/learn/documentation/create-for-web-and-mobile/designing-a-mobile-game-new-user-expectations
- Deconstructor of Fun, first-time flow, 2012-05: https://www.deconstructoroffun.com/blog//2012/05/5-points-for-killer-first-time-flow.html
- Deconstructor of Fun, data-question cases, 2025-08-18: https://www.deconstructoroffun.com/blog/2025/8/18/5-real-cases-where-better-data-questions-drove-game-growth
- devtodev tutorial optimisation: https://www.gamedeveloper.com/business/how-to-optimize-the-tutorial-for-your-game
- Andersen et al. 2012, tutorials vs game complexity: http://www.ccs.neu.edu/home/scooper/index_files/pub/andersen2012impact.pdf
- Tutorial effect on non-experts, MDPI: https://www.mdpi.com/2414-4088/4/3/41

### 5. Return triggers

- **Daily paths and streaks:**
  - MPL Rummy's 7-day task journey (A/B from 2023-06-16, 94k treatment vs 77k control) gave **+12.7 % D7**, relative.
  - Duolingo results are listed in section 1.
  - Silverman & Barasch: highlighting a broken streak costs about 16 pp of re-engagement.
  - So pause, do not reset, and use 1–2 freezes (rule 10).
- **Timed events:** TerraGenesis limited-time events gave **+8 % retention D7–14** and **+10 % D14–30** (Tilting Point case study).
- **Notifications:**
  - Airship (2023, 665B pushes) found about **3×** retention among users who received pushes. This is an association, not a measured lift.
  - **Roblox Experience Notifications** launched in Mar 2024. They are limited to **1 per user per experience per day** (since 2024-06-06) and sent only to **13+ users who opted in**. The in-experience permission prompt can be re-shown after 30 days.
  - No platform-wide lift has been published. Run a send/no-send holdout.
- **Social obligations:**
  - Invite prompts gave Boxing Beta about **10×** more friend joins. That is a different metric from retention.
  - Gifts and co-op should be asynchronous and optional.

Sources:
- MPL Rummy case study: https://ajaykothapalli.xyz/work/rummy-retention
- Tilting Point limited-time events: https://www.tiltingpoint.com/news/using-limited-time-events-to-improve-arpdau-in-established-games
- Airship push benchmarks, 2023: https://growth.airship.com/rs/313-QPJ-195/images/Airship-2023-Push-Notification-Benchmarks-en.pdf
- Google Play on notifications in games, 2018: https://medium.com/googleplaydev/optimizing-notifications-in-games-5efd6ba89701
- Roblox notification rate limits, 2024-06-06: https://devforum.roblox.com/t/updates-to-notification-rate-limits/3007106
- Roblox permission prompts, 2024: https://devforum.roblox.com/t/introducing-in-experience-notification-permission-prompts/2909125
- Roblox Experience Notifications docs: https://create.roblox.com/docs/production/promotion/experience-notifications
- Roblox player invite prompts: https://devforum.roblox.com/t/player-invite-prompts-update/2227159
- Duolingo retention lead interview, Dec 2024: https://www.latios.ai/lennys/episodes/jackson-shuttleworth
- GameAnalytics on appointment mechanics: https://www.gameanalytics.com/blog/appointment-mechanics-how-to-keep-your-players-in-game

### 6. Social stickiness

**Roblox's own numbers.** All are associations affected by selection bias:
- Social-loop users were **3×** as likely to be retained over 3 months (Investor Day 2021).
- Players who co-play with friends engage **1.5–2×** more (Q2 2025 earnings call).
- Co-play sessions last **1.9×** as long as solo ones (newsroom, Mar 2025).
- Intentional co-play days are an explicit Discovery signal.

**Academic evidence:**
- Guild membership predicts staying, and about **60 %** of non-guild players quit after roughly 3 weeks (Deng et al. 2013).
- The popular "guilds halve churn" claim is **not** substantiated.
- The Division: joining a community gave **+24 %** playtime and +18 pp group play (2019).

**Trading and status:**
- Adopt Me! added trade licences, trade history and confirmations for valuable trades.
- PS99 warns that scams cannot be undone.
- PS99 added clan leagues and shared bosses (Nov 2026).
- No measured leaderboard lift has been published. Prefer small or seasonal boards, server-local "top 10 in this server" views and rewards for participation.

Sources:
- Roblox Investor Day 2021: https://stockanalysis.com/stocks/rblx/transcripts/24571-investor-day-2021
- Roblox Q2 2025 earnings call: https://s27.q4cdn.com/984876518/files/doc_financials/2025/q2/Q2-2025-Earnings-Conference-Call-Transcript.pdf
- Roblox newsroom, Mar 2025: https://corp.roblox.com/newsroom/2025/03/unveiling-future-creation-native-3d-generation-collaborative-studio-tools-economy-expansion
- Deng et al. 2013: https://journals.sagepub.com/doi/10.1089/cyber.2012.0402
- Community cohesion in an MMO, HICSS 2016: https://www.computer.org/csdl/proceedings-article/hicss/2016/5670c266/12OmNzcxZ2i
- Network embeddedness in social network games, 2022: https://www.sciencedirect.com/science/article/pii/S0167811621000884
- Adopt Me! trade safety update: https://www.playadopt.me/news/trade-changes-and-scam-prevention-update
- PS99 update 101: https://www.biggames.io/post/pet-simulator-99-update-101
- PS99 update 103: https://www.biggames.io/post/pet-simulator-99-update-103

### 7. Content cadence

| Game | Cadence | Observed effect |
|---|---|---|
| Grow a Garden | Weekly updates during its growth phase (developer interview, 2025-09-07) | Peak **16.4M → 21.3M** (Jun 14 → Jun 21 2025, +30 % week over week) |
| Pet Simulator 99 | 60 weekly updates (from 2024-04-27), then **biweekly** from 2025-07-19; weekly again at points in late 2026 | Shows that cadence must stay sustainable |
| Blox Fruits | Major updates months apart (2025-12-23, 2026-09-05) with seasonal events between | Deep RPG; the big drops are tentpole moments |
| 99 Nights in the Forest | Weekly update and pre-update party | 14M CCU peak |

AppMagic's LiveOps 2025 report shows the industry layering daily/weekly objectives, weekend events and seasons. Use Roblox's weekly cohort analytics (Jul 2025) to measure D7/D30 *after* events, not just the CCU peak.

Sources:
- Grow a Garden developer interview, GamesBeat: https://gamesbeat.com/janzen-madsen-interview
- Insider Gaming on the Jun 2025 record: https://insider-gaming.com/roblox-grow-a-garden-shatters-all-time-player-record-for-second-week-in-a-row
- PS99 update 69 (switch to biweekly): https://biggames.io/post/pet-simulator-99-update-69
- PS99 update log: http://www.biggames.io/pet-simulator-99/updates
- Blox Fruits updates: https://bloxfruitsdb.wiki/updates
- AppMagic LiveOps 2025: https://appmagic.rocks/files/view/upload/Reports/EN_LiveOps2025.pdf
- Roblox cohort analytics, Jul 2025: https://devforum.roblox.com/t/analytics-track-new-user-retention-by-daily-and-weekly-cohort/3817030
- PeopleFun on live-ops events, 2021-11-02: https://www.applovin.com/blog/peoplefun-talks-liveops-events-at-pgc-digital-8

### 8. Guardrails for a young audience

**Roblox platform rules.**
- **Paid random items:**
  - Odds must be disclosed since 2019-07-09. Indirect paid paths count as paid (clarified May 2026), so paid luck boosts and rerolls make RNG "paid".
  - Use the per-player `PolicyService:GetPolicyInfoForPlayerAsync()` → `ArePaidRandomItemsRestricted` and `IsPaidItemTradingAllowed`.
  - Restricted for the UK (under 18, 2024), Australia (all users, 2024) and Brazil (under 18, Mar 2026). Belgium and the Netherlands are regulated markets.
- **Random rewards for watching video ads are prohibited.**
- **Free, gameplay-only RNG is not a paid random item.**
- **Deceptive engagement bait is banned:** misleading thumbnails and fake Robux giveaways.
- **Notifications** must be truthful, with no false urgency and no rewards for opting in.
- **Content maturity questionnaire** must be filled in accurately.
- **Age checks:** facial age checks for chat started in Nov 2025 and rolled out globally in Jan 2026.

**UK.**
- **ICO Children's Code** (statutory code):
  - Standard 13 (nudges): don't push children towards weaker privacy, and give equal-weight choices.
  - Standard 5 (detrimental use): don't use children's data in ways that harm wellbeing, which includes designs that make it hard to stop.
  - The ICO games audit toolkit flags countdowns, expiring offers and notifications.
- **Online Safety Act 2023:** child-safety duties for user-to-user features.
- **Loot boxes:** DCMS chose voluntary industry principles in Jul 2022 (parental controls for under-18 purchases). Independent research for government in Dec 2026 found gaps in how well they work.

**EU.**
- **DSA Art. 28** (binding): a high level of privacy, safety and security for minors.
- **Commission guidelines of 2025-07-14** (non-binding): turn off streaks, autoplay and excessive-use notifications **by default** for minors, show real-money costs, and protect minors from gambling-like paid random rewards.
- **CPC key principles on virtual currencies (2025-03-21):** show the real-money price and don't directly exhort children to buy.
- **Digital Fairness Act:** proposed 2026-11-11, not yet law.

**Loot box rulings.**
- **Belgium (Apr 2018):** paid boxes in Overwatch, FIFA 18 and CS:GO were gambling under the regulator's analysis.
- **Netherlands (Council of State, 2022-03-09):** the FIFA packs were *not* a game of chance in that case.
- **Brazil:** Digital ECA (Law 15.211, 2025-09-17, in force Mar 2026) bans paid loot boxes in games likely to be accessed by minors.
- **Australia (2024-09-22):** paid loot boxes are rated at least M, and simulated gambling is R18+.
- **Spain:** the bill lapsed.
- **US:** FTC v. Cognosphere (Genshin Impact), **$20M** (2025-01-17). It requires parental consent for under-16 loot box purchases, odds disclosure and direct-purchase options. FTC v. Epic, **$245M** (Mar 2023), over dark patterns.

**Factory line between "engaging" and "harmful":**
- ✅ Visible progress, truthful ETAs, free earned RNG with displayed odds, forgiving streaks, co-op bonuses, weekly events, and real natural stopping points.
- ❌ Paid or indirectly paid RNG for minors, engineered near-misses on chance outcomes, fake timers, punitive streak resets, guilt prompts, rewards for notification opt-in, and countdowns that lead to a purchase.

Sources:
- Roblox paid random items guidelines, 2019: https://devforum.roblox.com/t/guidelines-around-users-paying-for-random-virtual-items/307189
- Roblox paid random items docs: https://create.roblox.com/docs/production/monetization/paid-random-items
- Roblox paid random items clarification, 2026: https://devforum.roblox.com/t/clarifying-requirements-for-paid-random-items/4654622
- Roblox UK restriction: https://devforum.roblox.com/t/update-on-paid-random-items-restriction-for-uk-users-under-18/3072183
- Roblox Australia restriction: https://devforum.roblox.com/t/update-on-paid-random-items-restriction-for-australian-users/3153602
- Roblox Brazil (Digital ECA): https://en.help.roblox.com/hc/en-us/articles/48706630819476-Brazil-Digital-ECA-Updates
- Roblox Community Standards: https://about.roblox.com/community-standards
- Roblox content maturity: https://create.roblox.com/docs/production/promotion/content-maturity
- Roblox age checks, 2025-11: https://about.roblox.com/newsroom/2025/11/roblox-requires-age-checks-limits-minor-and-adult-chat
- ICO standard 13 (nudges): https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/childrens-information/childrens-code-guidance-and-resources/age-appropriate-design-a-code-of-practice-for-online-services/13-nudge-techniques
- ICO standard 5 (detrimental use): https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/childrens-information/childrens-code-guidance-and-resources/age-appropriate-design-a-code-of-practice-for-online-services/5-detrimental-use-of-data
- ICO nudge audit toolkit: https://ico.org.uk/for-organisations/advice-and-services/audits/data-protection-audit-framework/toolkits/age-appropriate-design/nudge-techniques
- Ofcom on gaming and the Online Safety Act: https://www.ofcom.org.uk/online-safety/illegal-and-harmful-content/the-online-safety-act-and-gaming-know-the-risks-know-the-rules-know-how-to-comply
- DCMS loot box response, Jul 2022: https://www.gov.uk/government/calls-for-evidence/loot-boxes-in-video-games-call-for-evidence/outcome/government-response-to-the-call-for-evidence-on-loot-boxes-in-video-games
- UK independent research on loot box principles, Dec 2026: https://www.gov.uk/guidance/loot-boxes-independent-research-into-industry-led-principles
- EU DSA text: https://eur-lex.europa.eu/eli/reg/2022/2065/oj/eng
- EU guidelines on protection of minors, 2025-07-14: https://digital-strategy.ec.europa.eu/en/library/commission-publishes-guidelines-protection-minors
- EU guidelines on EUR-Lex: https://eur-lex.europa.eu/eli/C/2025/5519/oj/eng
- CPC press release, 2025-03-21: https://ec.europa.eu/commission/presscorner/detail/en/ip_25_831
- Digital Fairness Act legislative train: https://www.europarl.europa.eu/legislative-train/package-consumer-package/file-digital-fairness-act
- Belgian Gaming Commission loot box report, 2018: https://www.gamingcommission.be/sites/default/files/2021-08/onderzoeksrapport-loot-boxen-Engels-publicatie.pdf
- Raad van State FIFA ruling, 2022-03-09: https://www.raadvanstate.nl/uitspraken/@130150/202005769-1-a3
- Brazil Digital ECA announcement: https://www.gov.br/planalto/en/latest-news/2026/03/brazil-establishes-regulatory-framework-to-protect-children-and-adolescents-online
- Australian classification rules: https://www.classification.gov.au/classification-ratings/new-classifications-for-gambling-content-video-games
- FTC Genshin Impact settlement, 2025-01: https://www.ftc.gov/news-events/news/press-releases/2025/01/genshin-impact-game-developer-will-be-banned-selling-lootboxes-teens-under-16-without-parental
- FTC Epic Games order, 2023-03: https://www.ftc.gov/news-events/news/press-releases/2023/03/ftc-finalizes-order-requiring-fortnite-maker-epic-games-pay-245-million-tricking-users-making

*Not legal advice. Get counsel before adding any paid chance mechanic.*

---

## Part 3: Machine-loadable rules

Genre keys: `simulator, tycoon, obby, collector, grow, raise, tame, rng, tower_defence, rpg, anime_fighter`.

- `check`: `sim` means checked by the progression simulator in CI, `telemetry` by live analytics after launch, and `lint` by static or code review.
- `tier`: E (evidence), P (platform/legal) or H (hypothesis, A/B test it).

```yaml
engagement_rules:
  version: 1
  generated: 2026-12-25
  all_genres: &all [simulator, tycoon, obby, collector, grow, raise, tame, rng, tower_defence, rpg, anime_fighter]
  idle_genres: &idle [simulator, tycoon, collector, grow, raise, tame, rng]
  rules:
    - id: R01_first_reward
      metric: seconds_from_spawn_to_first_reward
      op: "<="
      threshold: 10
      applies_to: *all
      check: sim
      tier: P
      source: https://create.roblox.com/docs/discovery
    - id: R01b_first_purchase
      metric: seconds_from_spawn_to_first_purchase_or_upgrade
      op: "<="
      threshold: 30
      applies_to: [simulator, tycoon, collector, grow, raise, tame, rng, tower_defence]
      check: sim
      tier: H
    - id: R02_early_bounce
      metric: share_new_players_leaving_before_180s
      op: "<"
      threshold: 0.25
      applies_to: *all
      check: telemetry
      tier: P
      source: https://create.roblox.com/docs/discovery
    - id: R03_unlock_gap_first10
      metric: max_seconds_between_meaningful_unlocks_minutes_0_to_10
      op: "<="
      threshold: 90
      applies_to: *all
      check: sim
      tier: H
      source: https://home.uchicago.edu/ourminsky/Goal-Gradient_Illusionary_Goal_Progress.pdf
    - id: R03b_unlock_gap_first30
      metric: max_seconds_between_meaningful_unlocks_minutes_10_to_30
      op: "<="
      threshold: 180
      applies_to: *all
      check: sim
      tier: H
    - id: R04_session_end_eta
      metric: exit_screen_shows_next_goal_with_eta
      op: "=="
      threshold: true
      applies_to: *all
      check: lint
      tier: E
      source: https://www.nature.com/articles/s41599-025-05000-w
    - id: R04b_eta_accuracy
      metric: abs_error_displayed_eta_vs_simulated_ratio
      op: "<="
      threshold: 0.20
      applies_to: *idle
      check: sim
      tier: H
    - id: R05_endowed_progress
      metric: initial_fill_ratio_of_first_progress_track
      op: between
      threshold: [0.10, 0.20]
      applies_to: *all
      check: lint
      tier: E
      source: https://academic.oup.com/jcr/article/32/4/504/1787425
    - id: R06_completable_set_session1
      metric: collection_sets_completable_in_first_session
      op: ">="
      threshold: 1
      applies_to: [collector, rng, tame, raise, grow, simulator, anime_fighter, tower_defence]
      check: sim
      tier: E
      source: https://academic.oup.com/jcr/article/50/5/945/7146034
    - id: R07_cost_growth
      metric: per_copy_cost_growth_factor
      op: between
      threshold: [1.07, 1.15]
      applies_to: *idle
      check: lint
      tier: E
      source: https://www.kongregate.com/pages/the-math-of-idle-games-part-i
    - id: R07b_dead_gap_pre_rebirth
      metric: max_minutes_without_meaningful_decision_before_first_rebirth_p50_persona
      op: "<="
      threshold: 5
      applies_to: *all
      check: sim
      tier: H
    - id: R07c_dead_gap_post_rebirth
      metric: max_minutes_without_meaningful_decision_after_first_rebirth_p50_persona
      op: "<="
      threshold: 15
      applies_to: *all
      check: sim
      tier: H
    - id: R08_first_rebirth_time
      metric: active_minutes_to_first_rebirth_available_p50
      op: between
      threshold: [20, 40]
      applies_to: [simulator, tycoon, collector, grow, rng, anime_fighter]
      check: sim
      tier: H
      source: https://www.gamedeveloper.com/design/the-math-of-idle-games-part-iii
    - id: R08b_rebuild_ratio
      metric: rebuild_time_to_previous_position_over_first_run_time
      op: "<="
      threshold: 0.33
      applies_to: [simulator, tycoon, collector, grow, rng, anime_fighter]
      check: sim
      tier: H
    - id: R08c_rebirth_preview
      metric: rebirth_ui_shows_reward_and_losses_before_confirm
      op: "=="
      threshold: true
      applies_to: [simulator, tycoon, collector, grow, rng, anime_fighter]
      check: lint
      tier: H
    - id: R09_session_length
      metric: median_session_minutes_week1
      op: between
      threshold: [12, 20]
      applies_to: *all
      check: telemetry
      tier: E
      source: https://www.gameanalytics.com/reports/2026-roblox-report
    - id: R09b_no_afk_farming_beyond_cap
      metric: designed_afk_minutes_per_day_beyond_discovery_cap
      op: "=="
      threshold: 0
      applies_to: *all
      check: lint
      tier: P
      source: https://create.roblox.com/docs/discovery
    - id: R10_daily_path
      metric: daily_reward_path_length_days
      op: "=="
      threshold: 7
      applies_to: *all
      check: lint
      tier: E
      source: https://ajaykothapalli.xyz/work/rummy-retention
    - id: R10b_streak_forgiveness
      metric: streak_behaviour_on_missed_day
      op: in
      threshold: [pause, freeze]
      forbidden: [reset_with_loss_screen]
      free_freezes: [1, 2]
      applies_to: *all
      check: lint
      tier: E
      source: https://blog.duolingo.com/how-duolingo-streak-builds-habit/
    - id: R11_offline_cap
      metric: starting_offline_progress_cap_hours
      op: ">="
      threshold: 8
      max_upgraded: 24
      applies_to: *idle
      check: lint
      tier: H
      source: https://onirealms.com/guides/how-offline-earnings-work
    - id: R12_first_coplay
      metric: minutes_to_first_social_touch
      op: "<="
      threshold: 5
      applies_to: *all
      check: sim
      tier: E
      source: https://create.roblox.com/docs/discovery
    - id: R12b_coop_bonus
      metric: coop_reward_multiplier_per_participant
      op: ">="
      threshold: 1.25
      solo_penalty_allowed: false
      applies_to: *all
      check: lint
      tier: H
      source: https://s27.q4cdn.com/984876518/files/doc_financials/2025/q2/Q2-2025-Earnings-Conference-Call-Transcript.pdf
    - id: R13_weekly_beat
      metric: days_between_content_updates_or_events
      op: "<="
      threshold: 7
      applies_to: *all
      check: telemetry
      tier: H
      source: https://gamesbeat.com/janzen-madsen-interview
    - id: R13b_major_update
      metric: weeks_between_major_updates
      op: "<="
      threshold: 6
      applies_to: *all
      check: telemetry
      tier: H
    - id: R13c_server_event
      metric: minutes_between_server_wide_events
      op: "<="
      threshold: 60
      event_duration_minutes: [3, 10]
      applies_to: [simulator, grow, rng, collector, tame, tower_defence, anime_fighter, tycoon]
      check: lint
      tier: H
    - id: R14_no_paid_rng_minors
      metric: paid_or_indirectly_paid_random_paths_reachable_when_policy_restricted
      op: "=="
      threshold: 0
      applies_to: *all
      check: lint
      tier: P
      source: https://create.roblox.com/docs/production/monetization/paid-random-items
    - id: R14b_policy_service_check
      metric: server_side_ArePaidRandomItemsRestricted_check_on_every_paid_random_path
      op: "=="
      threshold: true
      applies_to: *all
      check: lint
      tier: P
    - id: R14c_free_rng_odds_shown
      metric: free_rng_odds_displayed_in_game
      op: "=="
      threshold: true
      applies_to: [rng, collector, tame, raise, grow, anime_fighter, tower_defence, simulator]
      check: lint
      tier: H
    - id: R14d_no_engineered_near_miss
      metric: near_miss_outcomes_shown_above_true_rate
      op: "=="
      threshold: 0
      applies_to: *all
      check: lint
      tier: P
      source: https://pmc.ncbi.nlm.nih.gov/articles/PMC7214505
    - id: R15_notification_limit
      metric: experience_notifications_per_user_per_day
      op: "<="
      threshold: 1
      trigger_must_be: real_game_event
      applies_to: *all
      check: lint
      tier: P
      source: https://create.roblox.com/docs/production/promotion/experience-notifications
    - id: R15b_no_optin_rewards
      metric: rewards_gated_on_notification_optin
      op: "=="
      threshold: 0
      applies_to: *all
      check: lint
      tier: P
    - id: R15c_no_fake_urgency
      metric: countdowns_leading_to_purchase_or_not_backed_by_real_timer
      op: "=="
      threshold: 0
      applies_to: *all
      check: lint
      tier: P
      source: https://ico.org.uk/for-organisations/advice-and-services/audits/data-protection-audit-framework/toolkits/age-appropriate-design/nudge-techniques
    - id: R15d_stopping_points
      metric: max_minutes_between_natural_stopping_points
      op: "<="
      threshold: 20
      applies_to: *all
      check: sim
      tier: P
      source: https://digital-strategy.ec.europa.eu/en/library/commission-publishes-guidelines-protection-minors
  kpi_targets:
    source: https://www.gameanalytics.com/reports/2026-roblox-report
    d1: {ship: 0.13, scale: 0.16, platform_median: 0.103}
    d7: {ship: 0.03, platform_median: 0.016}
    d30: {ship: 0.01, platform_median: 0.005}
    avg_session_minutes: {ship: 12.0, platform_median: 9.8}
    sessions_per_player_per_day: {ship: 2.0, platform_median: 1.56}
```

---

*Method: five Parallel `pro` deep-research runs (science; Roblox benchmarks; idle maths and session design; return triggers, social and cadence; guardrails), plus a free fetch to verify the GameAnalytics 2026 report, Roblox Discovery docs and the Roblox experiments post. Parallel spend: about $0.50 of the $6 budget. Where sources disagree or are vendor-only (e.g. BLOXG genre tables), the report says so rather than adopting the number.*
