local Sfx = require("../packages/framework/src/Sfx")

return function(t)
	t.test("a cue's id comes from its sfx_ attribute, and none means silent", function()
		local attrs = { sfx_buy = 123, sfx_click = "rbxassetid://9", sfx_hatch = 0 }
		local function attr(name)
			return attrs[name]
		end
		t.expect(Sfx.id(attr, "buy") == "rbxassetid://123")
		t.expect(Sfx.id(attr, "click") == "rbxassetid://9")
		t.expect(Sfx.id(attr, "hatch") == nil, "zero is no sound")
		t.expect(Sfx.id(attr, "rebirth") == nil, "missing is no sound")
	end)

	t.test("sound effects follow the setting, on for older saves", function()
		t.expect(Sfx.enabled({ soundEffects = true }))
		t.expect(not Sfx.enabled({ soundEffects = false }))
		t.expect(Sfx.enabled({}), "a save from before the setting plays sound")
		t.expect(Sfx.enabled(nil))
	end)

	t.test("volume maps the saved 0..100 to a fader gain, older saves full", function()
		t.expect(Sfx.volume({ sfx = 40 }, "sfx") == 0.4)
		t.expect(Sfx.volume({ music = 80 }, "music") == 0.8)
		t.expect(Sfx.volume({ sfx = 150 }, "sfx") == 1, "clamped at full")
		t.expect(Sfx.volume({}, "sfx") == 1, "a save from before the setting is full")
		t.expect(Sfx.volume(nil, "music") == 1, "nil settings are full")
	end)

	-- A fake Instance/SoundService tree: AudioPlayer fakes record Play/Stop, wires record
	-- source and target, so the bus topology and the sync writes are checkable.
	local function fakeService(attrs: { [string]: any })
		local made: { any } = {}
		local rbx = {
			Instance = {
				new = function(class: string)
					local o = { ClassName = class, children = {} :: { any } }
					if class == "AudioPlayer" then
						function o:Play()
							o.played = true
						end
						function o:Stop()
							o.stopped = true
						end
					end
					table.insert(made, o)
					return o
				end,
			},
		}
		local ss = { attrs = attrs }
		function ss:GetAttribute(name: string)
			return self.attrs[name]
		end
		function ss:SetAttribute(name: string, value: any)
			self.attrs[name] = value
		end
		return rbx, ss, made
	end
	local function named(made: { any }, name: string): any
		for _, o in made do
			if o.Name == name then
				return o
			end
		end
		return nil
	end
	local function wiredTo(made: { any }, from: any): any
		for _, o in made do
			if o.ClassName == "Wire" and o.SourceInstance == from then
				return o.TargetInstance
			end
		end
		return nil
	end

	t.test("sync writes both bus gains; cues route through the SfxFader (#1567)", function()
		local rbx, ss, made = fakeService({ sfx_buy = 42 })
		local current = { sfx = 40, music = 80, soundEffects = true }
		local sfx = Sfx.new(rbx, ss, function()
			return current
		end)
		local sfxBus, musicBus = named(made, "SfxFader"), named(made, "MusicFader")
		t.expect(sfxBus ~= nil and musicBus ~= nil, "two bus faders")
		t.expect(
			math.abs(sfxBus.Volume - 0.4) < 1e-6 and math.abs(musicBus.Volume - 0.8) < 1e-6,
			"synced gains"
		)
		local out = wiredTo(made, sfxBus)
		t.expect(out ~= nil and wiredTo(made, musicBus) == out, "buses share one output")
		sfx.play("buy")
		local player
		for _, o in made do
			if o.ClassName == "AudioPlayer" and o.Asset == "rbxassetid://42" then
				player = o
			end
		end
		t.expect(player ~= nil and wiredTo(made, player) == sfxBus, "cue rides the bus")
		current = { sfx = 0, music = 0, soundEffects = true }
		sfx.sync()
		t.expect(sfxBus.Volume == 0 and musicBus.Volume == 0, "sliders can fully mute")
	end)

	t.test("play takes a playback speed and resets it next time (#888 streak pitch)", function()
		local rbx, ss, made = fakeService({ sfx_slideWhistle = 55 })
		local sfx = Sfx.new(rbx, ss, function()
			return { soundEffects = true }
		end)
		sfx.play("slideWhistle", 1.5)
		local player
		for _, o in made do
			if o.ClassName == "AudioPlayer" and o.Asset == "rbxassetid://55" then
				player = o
			end
		end
		t.expect(player ~= nil and player.PlaybackSpeed == 1.5, "the streak's pitch")
		sfx.play("slideWhistle")
		t.expect(player ~= nil and player.PlaybackSpeed == 1, "a lone tap plays flat")
	end)

	t.test("a looping MusicPlayer follows the sfx_music attribute", function()
		local rbx, ss, made = fakeService({ sfx_music = 777 })
		Sfx.new(rbx, ss, function()
			return { sfx = 100, music = 80 }
		end)
		local player = named(made, "MusicPlayer")
		t.expect(
			player ~= nil
				and player.Looping == true
				and player.Asset == "rbxassetid://777"
				and player.played == true,
			"looping music on its bus"
		)
		t.expect(wiredTo(made, player) == named(made, "MusicFader"), "music rides MusicFader")
		local rbx2, ss2, made2 = fakeService({})
		Sfx.new(rbx2, ss2, function()
			return { music = 80 }
		end)
		local player2 = named(made2, "MusicPlayer")
		t.expect(
			player2 ~= nil and player2.Asset == nil and player2.played ~= true,
			"no music attribute stays silent"
		)
	end)
end
