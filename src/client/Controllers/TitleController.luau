--!strict
-- Shows the main menu when the player joins, over a slow look at the hub, and hands the game over when
-- they press Play. The character is already standing at home, unless they pick their other bunker: then the
-- server opens that one first.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local BunkerTierCatalog = require(ReplicatedStorage:WaitForChild("Shared").Config.BunkerTierCatalog)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Preferences = require(script.Parent.Parent.Preferences)
local Layers = require(script.Parent.Parent.Ui.Layers)
local TitlePanel = require(script.Parent.Parent.Ui.TitlePanel)
local DeviceController = require(script.Parent.DeviceController)
local HudController = require(script.Parent.HudController)
local MenuController = require(script.Parent.MenuController)
local NetworkController = require(script.Parent.NetworkController)

local CAMERA_STEP = "TitleCamera"
-- The camera circles the middle of the hub.
local LOOK_AT = Vector3.new(0, 14, 0)
local DISTANCE, HEIGHT = 120, 58
local SECONDS_AROUND = 150
local REFRESH_SECONDS = 0.5
local OPEN_SECONDS = 20

local localPlayer = Players.LocalPlayer

local TitleController = { Name = "TitleController" }

local panel: TitlePanel.TitlePanel
local opening: number? = nil -- The bunker the server is getting ready.

local function moveCamera()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local share = if Preferences.allowsMotion() then os.clock() / SECONDS_AROUND else 0.1
	local angle = share * 2 * math.pi
	-- Set each frame, because Roblox takes the camera back when the character arrives.
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(
		LOOK_AT + Vector3.new(math.cos(angle) * DISTANCE, HEIGHT, math.sin(angle) * DISTANCE),
		LOOK_AT
	)
end

local function isReady(): boolean
	local character = localPlayer.Character
	return localPlayer:GetAttribute("BunkerTier") ~= nil
		and character ~= nil
		and character:FindFirstChildOfClass("Humanoid") ~= nil
end

local function secondSlot(ready: boolean): TitlePanel.Slot
	local tier = BunkerTierCatalog[PlayerState.number("Bunker2Tier")]
	if PlayerState.number("BunkerSlots") < 2 then
		return {
			title = "Second bunker",
			detail = if tier
				then "Kept safe. It opens with the Additional Bunker Save Slot"
				else "Optional, in the premium shop",
			canPlay = false,
		}
	end
	return {
		title = if tier then `Second {tier.displayName}` else "New bunker",
		detail = if tier
			then "Shares your cash, level and tools"
			else "Untouched rock, ready to dig",
		canPlay = ready,
	}
end

local function refresh()
	local ready = isReady() and opening == nil
	panel.setReady(
		ready,
		if ready then "Play" elseif opening then "Opening it" else "Getting your bunker ready"
	)
	local tier = BunkerTierCatalog[math.max(1, PlayerState.number("Bunker1Tier"))]
	local depth = math.max(1, PlayerState.number("Stat_deepestLayer"))
	panel.setSlots({
		{
			title = if ready then `Your {tier.displayName}` else "Loading",
			detail = if ready
				then `Level {PlayerState.level()}. Deepest layer {depth}. ${PlayerState.commas(
					PlayerState.number("Cash")
				)}`
				else "",
			canPlay = ready,
		},
		secondSlot(ready),
	})
end

-- Asks for the other bunker and waits until it is there. Returns false when the server does not open it.
local function openBunker(index: number): boolean
	opening = index
	refresh()
	NetworkController.send("OpenBunker", index)
	local deadline = os.clock() + OPEN_SECONDS
	while
		os.clock() < deadline
		and (
			PlayerState.number("ActiveBunker") ~= index
			or localPlayer:GetAttribute("SwitchingBunker")
		)
	do
		task.wait(0.1)
	end
	opening = nil
	refresh()
	return PlayerState.number("ActiveBunker") == index
end

-- `slot` is nil for the bunker that is already open.
local function play(slot: number?)
	if not Layers.isOpen("Title") or opening then
		return
	end
	if slot and slot ~= PlayerState.number("ActiveBunker") and not openBunker(slot) then
		return
	end
	HudController.closeMenus()
	RunService:UnbindFromRenderStep(CAMERA_STEP)
	panel.setVisible(false)
	Layers.set("Title", false)
	GuiService.SelectedObject = nil
	local camera = Workspace.CurrentCamera
	local character = localPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
	GuiService.TouchControlsEnabled = true
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true)
end

function TitleController.Init()
	Layers.set("Title", true)
end

function TitleController.Start()
	panel = TitlePanel.new(localPlayer:WaitForChild("PlayerGui"), {
		play = play,
		encyclopedia = function()
			MenuController.open("Items")
		end,
		settings = function()
			MenuController.open("Settings")
		end,
	})
	refresh()
	panel.setVisible(true)
	HudController.onAlert(panel.setAlert)
	GuiService.TouchControlsEnabled = false
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Camera.Value + 1, moveCamera)

	local function selectForGamepad()
		if
			Layers.isOpen("Title")
			and not Layers.isOpen("Menu")
			and DeviceController.current() == "Gamepad"
		then
			GuiService.SelectedObject = panel.firstButton()
		end
	end
	selectForGamepad()
	DeviceController.Changed:Connect(selectForGamepad)
	-- Back from the encyclopedia or the settings.
	Layers.Changed:Connect(function()
		panel.setVisible(Layers.isOpen("Title") and not Layers.isOpen("Menu"))
		task.defer(selectForGamepad)
	end)

	task.spawn(function()
		while Layers.isOpen("Title") do
			refresh()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return TitleController
