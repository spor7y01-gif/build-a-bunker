--!strict
-- The menu: which pages it has, and what opens and closes it. Each page is a module in Pages. Everything
-- shown comes from attributes that the server sets on the player, and every button is a request that the
-- server may refuse. Any page can be read anywhere, but trading needs the player to stand at the right
-- place.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local UiTheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UiTheme)
local Pages = script.Parent.Parent.Pages
local Achievements = require(Pages.Achievements)
local Bunker = require(Pages.Bunker)
local Challenges = require(Pages.Challenges)
local DisasterEncyclopedia = require(Pages.DisasterEncyclopedia)
local Inventory = require(Pages.Inventory)
local ItemEncyclopedia = require(Pages.ItemEncyclopedia)
local Leaderboards = require(Pages.Leaderboards)
local People = require(Pages.People)
local Profile = require(Pages.Profile)
local Quests = require(Pages.Quests)
local Settings = require(Pages.Settings)
local Shop = require(Pages.Shop)
local Showcase = require(Pages.Showcase)
local Tools = require(Pages.Tools)
local Trade = require(Pages.Trade)
local PlayerState = require(script.Parent.Parent.PlayerState)
local Layers = require(script.Parent.Parent.Ui.Layers)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)
local BuildController = require(script.Parent.BuildController)
local DeviceController = require(script.Parent.DeviceController)
local HudController = require(script.Parent.HudController)
local SystemsController = require(script.Parent.SystemsController)

local INPUT_PRIORITY = 2002
-- Above build mode and the camera, while the menu is open.
local OPEN_INPUT_PRIORITY = 2003
-- How often the menu checks where the player stands while it is open.
local PLACE_CHECK_SECONDS = 0.3
-- Which page each prompt opens.
local PAGE_OF_STATION: { [string]: string } = {
	ToolShop = "Tools",
	ResourceExchange = "Trade",
	SellBox = "Trade",
	Tutorial = "Challenges",
	BunkerShowcase = "Showcase",
}

local localPlayer = Players.LocalPlayer

local MenuController = { Name = "MenuController" }

local panel: MenuPanel.MenuPanel
local openInput: InputContext
local menuButton: TextButton
local lastPage = "Bunker"
local openedAt: ProximityPrompt? = nil
local foldedChat = false

local function refresh()
	-- Someone who sees the dot knows without opening anything that a reward waits.
	local waiting = PlayerState.dailyIsReady()
	panel.setBadge("Quests", waiting)
	local dot = menuButton:FindFirstChild("Badge") :: Frame
	dot.Visible = waiting
	if panel.current() then
		local used, capacity =
			PlayerState.number("BackpackUsed"), PlayerState.number("BackpackCapacity")
		panel.setMoney(
			`${PlayerState.commas(PlayerState.number("Cash"))}`,
			`Bag {used}/{capacity}`,
			used >= capacity and capacity > 0
		)
		panel.refresh()
	end
end

-- Attributes change several at a time, so the menu catches up once afterwards.
local waiting = false
local function refreshSoon()
	if not waiting then
		waiting = true
		task.defer(function()
			waiting = false
			refresh()
		end)
	end
end

-- Roblox draws the chat over everything else, where it would take the menu's clicks. It comes back only
-- if the player had it open.
local function setChatFolded(folded: boolean)
	if folded == foldedChat then
		return
	end
	-- These fail while Roblox's own interface is still starting, and then there is no chat to fold.
	pcall(function()
		if not folded then
			StarterGui:SetCore("ChatActive", true)
			foldedChat = false
		elseif StarterGui:GetCore("ChatActive") then
			StarterGui:SetCore("ChatActive", false)
			foldedChat = true
		end
	end)
end

local function selectForGamepad()
	if DeviceController.current() == "Gamepad" then
		GuiService.SelectedObject = panel.firstButton()
	end
end

local function updateHint()
	panel.setHint(
		if DeviceController.current() == "Gamepad" then "L1 and R1: change page\nB: close" else nil
	)
end

-- Opens a page by name. Other screens use this too.
function MenuController.open(page: string)
	BuildController.stop()
	panel.open(page)
	lastPage = page
	selectForGamepad()
end

local function toggle(page: string?)
	local current = panel.current()
	if current and (page == nil or current == page) then
		panel.close()
	else
		MenuController.open(page or lastPage)
	end
end

local function newContext(name: string, priority: number): InputContext
	local context = Instance.new("InputContext")
	context.Name = name
	context.Priority = priority
	return context
end

local function bind(context: InputContext, name: string, keys: { Enum.KeyCode }, press: () -> ())
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	action.Pressed:Connect(function()
		if not UserInputService:GetFocusedTextBox() then
			press()
		end
	end)
end

local function bindKeys()
	local always = newContext("MenuInput", INPUT_PRIORITY)
	bind(always, "Menu", { Enum.KeyCode.M, Enum.KeyCode.DPadDown }, function()
		-- A gamepad moves through the open menu with the D-pad.
		if panel.current() and DeviceController.current() == "Gamepad" then
			return
		end
		if not Layers.isOpen("Title") or panel.current() then
			toggle(nil)
		end
	end)
	always.Parent = ReplicatedStorage

	openInput = newContext("MenuOpenInput", OPEN_INPUT_PRIORITY)
	openInput.Enabled = false
	-- Keeps these buttons from also turning a structure or the camera.
	openInput.Sink = true
	local function step(by: number)
		panel.step(by)
		lastPage = panel.current() or lastPage
		selectForGamepad()
	end
	bind(openInput, "CloseMenu", { Enum.KeyCode.ButtonB }, function()
		panel.close()
	end)
	bind(openInput, "NextPage", { Enum.KeyCode.ButtonR1 }, function()
		step(1)
	end)
	bind(openInput, "LastPage", { Enum.KeyCode.ButtonL1 }, function()
		step(-1)
	end)
	openInput.Parent = ReplicatedStorage
end

local function watchPrompts()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local page = PAGE_OF_STATION[prompt:GetAttribute("Station") :: string]
		if not page then
			return
		end
		if prompt:GetAttribute("OwnerPlotId") and not PlayerState.atSellBox() then
			HudController.say("Only the owner can sell here", "Bad")
			return
		end
		MenuController.open(page)
		openedAt = prompt
	end)
	-- Walking away from a shop closes what it opened.
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if prompt ~= openedAt then
			return
		end
		local at = PlayerState.position()
		local part = prompt.Parent
		local isNear = at ~= nil
			and part ~= nil
			and part:IsA("BasePart")
			and (at - part.Position).Magnitude <= prompt.MaxActivationDistance
		if not isNear then
			panel.close()
		end
	end)
end

function MenuController.Init()
	panel = MenuPanel.new(localPlayer:WaitForChild("PlayerGui"), function()
		local isOpen = panel.current() ~= nil
		Layers.set("Menu", isOpen)
		openInput.Enabled = isOpen
		if not isOpen then
			openedAt = nil
			GuiService.SelectedObject = nil
		end
		setChatFolded(isOpen)
		refresh()
	end)
	local function add(
		section: string,
		name: string,
		label: string,
		icon: string,
		build: (tab: MenuPanel.Tab) -> () -> (),
		fills: boolean?
	)
		panel.addPage({
			section = section,
			name = name,
			label = label,
			icon = icon,
			build = build,
			fills = fills,
		})
	end
	add("Bunker", "Bunker", "Bunker", "Bunker", Bunker)
	add("Bunker", "Systems", "Systems", "Power", SystemsController.buildTab)
	add("Bunker", "Inventory", "Inventory", "Backpack", Inventory)
	add("Bunker", "Tools", "Tool shop", "Tools", Tools)
	add("Bunker", "Trade", "Exchange", "Trade", Trade)
	add("Progress", "Quests", "Quests", "Quests", Quests)
	add("Progress", "Achievements", "Achievements", "Achievements", Achievements)
	add(
		"Progress",
		"Leaderboards",
		"Leaderboards",
		"Leaderboards",
		Leaderboards(function(player: Player)
			Profile.show(player)
			MenuController.open("Profile")
		end)
	)
	add("Progress", "Profile", "Profile", "Profile", Profile.build)
	local function openPlayer(player: Player)
		People.choose(player)
		MenuController.open("People")
	end
	add("Together", "People", "Players", "People", People.build)
	add("Together", "Showcase", "Showcase", "Showcase", Showcase(openPlayer))
	add(
		"Together",
		"Challenges",
		"Challenges",
		"Challenges",
		Challenges(function()
			panel.close()
		end)
	)
	add("Encyclopedia", "Items", "Items", "Items", ItemEncyclopedia, true)
	add("Encyclopedia", "Disasters", "Disasters", "Warning", DisasterEncyclopedia, true)
	add("More", "Shop", "Premium shop", "Shop", Shop.build, true)
	add("More", "Settings", "Settings", "Settings", Settings)
end

function MenuController.Start()
	menuButton = HudController.addButton(
		"MenuToggle",
		"Menu",
		"Menu",
		UiTheme.color.quiet,
		"Your bunker, tools, goals, encyclopedia and settings"
	)
	local dot = Instance.new("Frame")
	dot.Name = "Badge"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, 9, 0, 4)
	dot.Size = UDim2.fromOffset(12, 12)
	dot.BackgroundColor3 = Color3.fromHex(UiTheme.color.good)
	dot.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dot
	dot.Parent = menuButton
	menuButton.Activated:Connect(function()
		toggle(nil)
	end)

	bindKeys()
	watchPrompts()
	HudController.onAlert(panel.setAlert)
	HudController.onBackpackPressed(function()
		toggle("Inventory")
	end)
	SystemsController.onPressed(function()
		toggle("Systems")
	end)
	HudController.onCloseMenus(panel.close)
	DeviceController.Changed:Connect(function()
		updateHint()
		-- The frame around a selected button belongs to a gamepad only.
		if DeviceController.current() ~= "Gamepad" then
			GuiService.SelectedObject = nil
		elseif panel.current() then
			selectForGamepad()
		end
	end)
	updateHint()

	localPlayer.AttributeChanged:Connect(refreshSoon)
	refresh()
	task.spawn(function()
		while true do
			task.wait(PLACE_CHECK_SECONDS)
			refresh()
		end
	end)
end

return MenuController
