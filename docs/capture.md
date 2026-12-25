# Recording promo footage with a moment timeline

Promo clips (`lune run tools/trailer/series`) cut on real gameplay. Luau Execution can't record video, so you record the footage in Roblox Studio, and a capture run saves a timeline of the real moments (rare pulls, boss kills, milestones) to line the clips up with (#328).

1. **Open the game** in Studio (`rojo build games/<slug>/default.project.json -o build/<slug>.rbxl`, or `rojo serve`) and press **Play**. The capture switch only exists in a Studio play session, on the server. Leave `HttpService` requests off: the timeline is printed, never sent anywhere.
2. **Start recording video**: OBS at **1080x1920** (portrait canvas, 30 or 60 fps) around the play window, or Studio's own video recorder if your Studio has one.
3. **Start the timeline at the same moment**: in the Command Bar, in the **Server** view, run
   `game:GetService("ServerScriptService"):SetAttribute("PromoCapture", true)`
   (or tick the `PromoCapture` attribute on ServerScriptService in the Properties panel).
4. **Play the moments** your spec's `promo.moments` name: roll until a rare pull, clear a dungeon, rank up. Only server-confirmed events are marked.
5. **Stop the timeline and the video together**: set `PromoCapture` to `false` (or clear it). The Output window prints the timeline JSON between `PROMO_TIMELINE_BEGIN` and `PROMO_TIMELINE_END`.
6. **Save the files**: save the video as `moment-N.mp4` (N counts up per take) in the game's footage folder, `games/<slug>/captures/` (git ignores everything there except its README, so recordings stay on your machine). Select everything in the Output window, copy it into `output.log`, then run
   `lune run tools/trailer/timeline output.log timeline.json`
   It keeps the last capture in the log. Then plan the clips on the real moments:
   `lune run tools/trailer/series games/<slug>/spec.yaml build/clips timeline.json`

Times in the timeline are seconds from step 3, so start the video and the timeline together. `lune run tools/trailer/footage games/<slug>/spec.yaml` lists every clip slot (`games/<slug>/captures/<slot>.mp4`), found or missing, and exits 1 while any is missing (`allow-missing` for CI). One take is one `moment-N.mp4` plus one `timeline.json`.
