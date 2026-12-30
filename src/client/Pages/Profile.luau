--!strict
-- A player's profile and bunker statistics. It shows the local player unless the leaderboard asked for
-- someone else, because everyone's stats are published to the whole server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BunkerTierCatalog = require(Shared.Config.BunkerTierCatalog)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local ToolCatalog = require(Shared.Config.ToolCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local Progression = require(Shared.Util.Progression)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)
local Widgets = require(script.Parent.Parent.Ui.Widgets)

local PORTRAIT = 72

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

local Profile = {}

local shownPlayer: Player = localPlayer

function Profile.show(player: Player)
	shownPlayer = player
end

local function duration(seconds: number): string
	local minutes = math.floor(seconds / 60)
	return if minutes < 60 then `{minutes} min` else `{minutes // 60} h {minutes % 60} min`
end

function Profile.build(tab: MenuPanel.Tab): () -> ()
	local head = tab.row("Head", nil, {
		{
			name = "Mine",
			colorHex = color.neutral,
			press = function()
				Profile.show(localPlayer)
			end,
		},
	})
	local portrait = Instance.new("ImageLabel")
	portrait.Name = "Portrait"
	portrait.Size = UDim2.fromOffset(PORTRAIT, PORTRAIT)
	portrait.BackgroundColor3 = Color3.fromHex(color.sunken)
	portrait.BorderSizePixel = 0
	Widgets.rounded(portrait, UiTheme.corner.medium)
	head.addFront(portrait)
	local pictured: Player? = nil

	tab.heading("Underground")
	local setDig = tab.tiles({ "Deepest layer", "Blocks dug", "Cash earned" })
	tab.heading("Bunker")
	local setBunker = tab.tiles({ "Most structures", "Most machines", "Durability repaired" })
	tab.heading("Disasters")
	local setDisaster = tab.tiles({ "Survived", "Nothing broken", "Minutes at ease" })
	tab.heading("Player")
	local setPlayer = tab.tiles({ "Achievements", "Tools", "Time played" })

	return function()
		if not shownPlayer.Parent then
			shownPlayer = localPlayer
		end
		local player = shownPlayer
		local function stat(name: string): number
			return PlayerState.numberOf(player, `Stat_{name}`)
		end
		if pictured ~= player then
			pictured = player
			portrait.Image = ""
			task.spawn(function()
				-- Fails without a connection, and then the square stays empty.
				local ok, image = pcall(function(): string
					return (
						Players:GetUserThumbnailAsync(
							player.UserId,
							Enum.ThumbnailType.HeadShot,
							Enum.ThumbnailSize.Size150x150
						)
					)
				end)
				if ok and pictured == player then
					portrait.Image = image
				end
			end)
		end

		local level, into = Progression.levelFor(PlayerState.numberOf(player, "Xp"))
		local needed = Progression.xpForNext(level)
		local tier = BunkerTierCatalog[math.max(1, PlayerState.numberOf(player, "BunkerTier"))]
		head.setText(player.DisplayName, `Level {level}. Lives in a {tier.displayName}.`)
		head.setProgress(if needed then into / needed else 1, color.good)
		head.setButton("Mine", if player ~= localPlayer then "My profile" else nil, true)

		setDig("Deepest layer", tostring(math.max(1, stat("deepestLayer"))))
		setDig("Blocks dug", PlayerState.commas(stat("cellsDug")))
		setDig("Cash earned", `${PlayerState.commas(stat("cashEarned"))}`)
		setBunker("Most structures", PlayerState.commas(stat("mostStructures")))
		setBunker("Most machines", PlayerState.commas(stat("mostRunning")))
		setBunker("Durability repaired", PlayerState.commas(stat("repairs")))
		setDisaster("Survived", PlayerState.commas(stat("disastersSurvived")))
		setDisaster("Nothing broken", PlayerState.commas(stat("disastersIntact")))
		setDisaster("Minutes at ease", PlayerState.commas(stat("comfortMinutes")))

		local done, owned = 0, 0
		for _, entry in ProgressionConfig.achievements do
			if player:GetAttribute(`Achievement_{entry.id}`) == true then
				done += 1
			end
		end
		for _, tool in ToolCatalog do
			if player:GetAttribute(`Tool_{tool.id}`) then
				owned += 1
			end
		end
		setPlayer("Achievements", `{done}/{#ProgressionConfig.achievements}`)
		setPlayer("Tools", `{owned}/{#ToolCatalog}`)
		-- The stat counts the visits before this one.
		local startedAt = player:GetAttribute("VisitStartedAt")
		local now = if type(startedAt) == "number"
			then math.max(0, Workspace:GetServerTimeNow() - startedAt)
			else 0
		setPlayer("Time played", duration(stat("secondsPlayed") + now))
	end
end

return Profile
