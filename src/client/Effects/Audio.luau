--!strict
-- Plays sounds from AssetCatalog by name: our own file once it is uploaded, and otherwise a sound that
-- comes with Roblox.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AssetCatalog = require(ReplicatedStorage:WaitForChild("Shared").Config.AssetCatalog)

local Preferences = require(script.Parent.Parent.Preferences)

local MAX_AT_ONCE = 6

local Audio = {}

local output = Instance.new("AudioDeviceOutput")
output.Name = "Effects"
output.Parent = SoundService
-- Everything goes through this, so the player's volume applies to all of it.
local master = Instance.new("AudioFader")
master.Name = "EffectsVolume"
master.Parent = SoundService
local playing = 0

local function connect(from: Instance, to: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = from
	wire.TargetInstance = to
	wire.Parent = from
end

connect(master, output)
Preferences.follow("EffectsVolume", function()
	master.Volume = Preferences.number("EffectsVolume")
end)

local function make(name: string): (AudioPlayer?, number)
	local own = AssetCatalog.sounds[name]
	local builtIn = AssetCatalog.builtInSounds[name]
	local uploaded = own ~= nil and own.robloxId > 0
	if not uploaded and not builtIn then
		return nil, 0
	end
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = if uploaded then `rbxassetid://{own.robloxId}` else builtIn.asset
	player.PlaybackSpeed = if uploaded then 1 else builtIn.speed
	player.Looping = if uploaded then own.looped else builtIn.looped
	player.Parent = SoundService
	connect(player, master)
	return player, if uploaded then own.volume else builtIn.volume
end

-- Once. `share` of the usual volume, and `pitch` times the usual speed.
function Audio.play(name: string, share: number, pitch: number?)
	if share <= 0.02 or playing >= MAX_AT_ONCE then
		return
	end
	local player, volume = make(name)
	if player then
		playing += 1
		player.Volume = volume * share
		player.PlaybackSpeed *= pitch or 1
		player:Play()
		task.delay(6, function()
			playing -= 1
			player:Destroy()
		end)
	end
end

-- A sound that goes on until it is told to stop. Its volume glides.
export type Loop = { setShare: (share: number) -> () }

function Audio.loop(name: string): Loop
	local player: AudioPlayer? = nil
	local volume = 0
	local current = 0
	return {
		setShare = function(share: number)
			if share == current then
				return
			end
			current = share
			if not player then
				player, volume = make(name)
				if player then
					player.Volume = 0
				end
			end
			local existing = player
			if existing then
				if share > 0 and not existing.IsPlaying then
					existing:Play()
				end
				local tween =
					TweenService:Create(existing, TweenInfo.new(1.5), { Volume = volume * share })
				tween:Play()
				tween.Completed:Once(function()
					if current == 0 then
						existing:Stop()
					end
				end)
			end
		end,
	}
end

return Audio
