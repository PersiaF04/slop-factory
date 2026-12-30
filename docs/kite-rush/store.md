# Kite Rush: store page text

For Persia to paste into Creator Hub after the final look (#1570), as the public beta opens
(#1568): the page text goes live as soon as it is saved, so not before. Steps at the end. Every claim below names a
feature that is in the game. `tests/KiteRushStore.spec.luau` keeps the description under
Roblox's 1000-character limit, the tagline short and every word clear of the IP guard.

## Title

Kite Rush

## Tagline

Tap the wind. Fly the silliest skies.

## Genre

Simulation > Incremental Simulator

## Description

```text
Tap to catch the wind, fly your paper kite higher and hatch sky critters that help it soar!

Train Breeze to climb a ladder of ridiculous skies: Windy Cliffs, Storm Peak, the Crystal Canopy, Spaghetti Reef, the Toaster Galaxy, Grandma's Attic Dimension, then out past the Moon Bounce House all the way to The Final Kite.

- Hatch critters from a new egg in every zone, then fuse and enchant them
- Rebirth to multiply every gust
- Fly through Sky Rings, win kite tangle duels and nail a Perfect flare in the Kite Dive
- Ride out the MEGA HURRICANE for boosted gusts and extra eggs
- Daily streak gifts, quests and kites crafted in the Kite Workshop
- Team up in limited-time events

Plays on phone, tablet, computer and console.

Kite Rush is in public beta: tell us what you think!
```

## How to paste it

1. Open [Creator Hub](https://create.roblox.com/dashboard/creations), pick **Kite Rush**, then
   **Configure > Basic Info**.
2. **Name**: `Kite Rush`.
3. **Description**: copy everything inside the box above, without the three back-ticks. It is
   under Roblox's 1000-character limit (`tests/KiteRushStore.spec.luau` checks it).
4. **Genre**: Simulation. **Subgenre**: Incremental Simulator. If Creator Hub has already filled
   these in, check that they match.
5. **Icon** and **Thumbnails**: upload the PNGs from `games/kite-rush/art/store/`. Do the icon
   first, then the thumbnails in this order: `thumbnail` (gliding over the hub),
   `thumbnailWurm` (the Mega-Wurm breach) and `thumbnailHatch` (the hatch reveal). These are
   the images the Upload assets workflow also put on Roblox.
6. Click **Save changes**, then open the game's page in a logged-out browser window to check it.
7. **Tagline**: Roblox has no field for it. Use it as the first line of ads and social posts.
8. **Translations**: paste the Spanish, Portuguese, French and German pages from
   [store-translations.md](store-translations.md) the same way, under **Localization**.
