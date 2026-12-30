--!strict
-- Players who went down in a disaster and wait for somebody to help them up. DisasterService decides who
-- goes down and what helping is worth. Clients see DownUntil on the Player, in server time.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SocialConfig = require(ReplicatedStorage.Shared.Config.SocialConfig)
local Guard = require(ReplicatedStorage.Shared.Util.Guard)

type Down = { character: Model, prompt: ProximityPrompt, endsAt: number }

local STEP_SECONDS = 0.25
-- Holding the button is timed by the client, and messages do not arrive evenly spaced.
local HOLD_MARGIN = 0.7
local REACH_MARGIN_STUDS = 6

local RescueService = { Name = "RescueService" }

local downs: { [Player]: Down } = {}
local onHelped: ((rescuer: Player, player: Player) -> ())? = nil

-- Runs when somebody was helped up. There is one listener.
function RescueService.setHelped(listener: (rescuer: Player, player: Player) -> ())
	onHelped = listener
end

function RescueService.isDown(player: Player): boolean
	return downs[player] ~= nil
end

-- Lets the player move again, if they were down.
function RescueService.release(player: Player)
	local down = downs[player]
	if not down then
		return
	end
	downs[player] = nil
	player:SetAttribute("DownUntil", nil)
	down.prompt:Destroy()
	local root = down.character.PrimaryPart
	if root then
		root.Anchored = false
	end
end

local function canHelp(rescuer: Player, player: Player): boolean
	local character, other = rescuer.Character, player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not other or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local distance = (character:GetPivot().Position - other:GetPivot().Position).Magnitude
	return rescuer ~= player
		and downs[rescuer] == nil
		and distance <= SocialConfig.rescueReachStuds + REACH_MARGIN_STUDS
end

-- Holds the player in place until somebody helps, `release` is called or the time is up, which knocks them
-- out. Returns false when their character cannot go down.
function RescueService.down(player: Player): boolean
	local character = player.Character
	local root = character and character.PrimaryPart
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if downs[player] or not character or not root or not humanoid then
		return false
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RescuePrompt"
	prompt.ObjectText = player.DisplayName
	prompt.ActionText = "Help up"
	prompt.HoldDuration = SocialConfig.rescueHoldSeconds
	prompt.MaxActivationDistance = SocialConfig.rescueReachStuds
	prompt.RequiresLineOfSight = false

	local heldSince: { [Player]: number } = {}
	prompt.PromptButtonHoldBegan:Connect(function(rescuer: Player)
		heldSince[rescuer] = os.clock()
	end)
	prompt.Triggered:Connect(function(rescuer: Player)
		local since = heldSince[rescuer]
		if
			since
			and os.clock() - since >= SocialConfig.rescueHoldSeconds * HOLD_MARGIN
			and downs[player]
			and canHelp(rescuer, player)
		then
			RescueService.help(rescuer, player)
		end
	end)

	humanoid.Health = 1
	root.Anchored = true
	prompt.Parent = root
	downs[player] = {
		character = character,
		prompt = prompt,
		endsAt = os.clock() + SocialConfig.downSeconds,
	}
	player:SetAttribute("DownUntil", Workspace:GetServerTimeNow() + SocialConfig.downSeconds)
	return true
end

-- The prompt has checked everything by the time this runs.
function RescueService.help(rescuer: Player, player: Player)
	local down = downs[player]
	if not down then
		return
	end
	local humanoid = down.character:FindFirstChildOfClass("Humanoid")
	RescueService.release(player)
	if humanoid then
		humanoid.Health = humanoid.MaxHealth * SocialConfig.rescuedHealthShare
	end
	if onHelped then
		onHelped(rescuer, player)
	end
end

function RescueService.Start()
	Players.PlayerRemoving:Connect(RescueService.release)
	task.spawn(function()
		while true do
			task.wait(STEP_SECONDS)
			for player, down in table.clone(downs) do
				Guard.call("watch who is down", function()
					local humanoid = down.character:FindFirstChildOfClass("Humanoid")
					local isGone = player.Character ~= down.character
						or not humanoid
						or humanoid.Health <= 0
					if isGone or os.clock() >= down.endsAt then
						RescueService.release(player)
						if humanoid and not isGone then
							humanoid.Health = 0
						end
					end
				end)
			end
		end
	end)
end

return RescueService
