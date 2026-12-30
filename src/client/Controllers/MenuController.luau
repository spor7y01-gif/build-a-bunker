--!strict
-- The menu: what the player carries, their bunker and goals, its machines, the tool shop and the exchange. Everything
-- shown comes from attributes that the server sets on the player, and every button is a request that
-- the server may refuse. Any tab can be read anywhere, but trading needs the player to stand at the
-- right place.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BunkerTierCatalog = require(Shared.Config.BunkerTierCatalog)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local MaterialCatalog = require(Shared.Config.MaterialCatalog)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local ToolCatalog = require(Shared.Config.ToolCatalog)
local ToolUpgradeConfig = require(Shared.Config.ToolUpgradeConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local BuildCost = require(Shared.Util.BuildCost)
local PlotSpace = require(Shared.Util.PlotSpace)
local Progression = require(Shared.Util.Progression)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)
local BuildController = require(script.Parent.BuildController)
local DeviceController = require(script.Parent.DeviceController)
local HudController = require(script.Parent.HudController)
local NetworkController = require(script.Parent.NetworkController)
local SystemsController = require(script.Parent.SystemsController)

local INPUT_PRIORITY = 2002
local SECONDS_PER_DAY = 86400
-- How often the menu checks where the player stands while it is open.
local PLACE_CHECK_SECONDS = 0.3
local BUY_MANY = 5
-- Which tab each prompt opens.
local TAB_OF_STATION =
	{ ToolShop = "Tools", ResourceExchange = "Trade", SellBox = "Trade" } :: { [string]: string }

local palette = WorldConfig.palette
local localPlayer = Players.LocalPlayer

local MenuController = { Name = "MenuController" }

local panel: MenuPanel.MenuPanel
local refreshers: { [string]: { () -> () } } = {}
local openedAt: ProximityPrompt? = nil
local foldedChat = false

local function number(name: string): number
	local value = localPlayer:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function carried(materialId: string): number
	return number(`Material_{materialId}`)
end

local function canPay(cost: BuildCost.Cost): boolean
	if number("Cash") < cost.cash then
		return false
	end
	for id, count in cost.materials do
		if carried(id) < count then
			return false
		end
	end
	return true
end

local function plural(count: number, word: string): string
	return if count == 1 then `1 {word}` else `{count} {word}s`
end

local function position(): Vector3?
	local character = localPlayer.Character
	return if character then character:GetPivot().Position else nil
end

local function isAt(stationId: string): boolean
	local at = position()
	for _, station in WorldConfig.stations do
		if at and station.id == stationId and station.isOpen then
			local offset = Vector3.new(at.X - station.x, 0, at.Z - station.z)
			return offset.Magnitude <= EconomyConfig.stationReachStuds
		end
	end
	return false
end

local function atSellBox(): boolean
	local at = position()
	local plotId = if at then PlotSpace.locate(at) else nil
	local states = ReplicatedStorage:FindFirstChild("PlotStates")
	local state = if states and plotId then states:FindFirstChild(tostring(plotId)) else nil
	if not at or not plotId or not state then
		return false
	end
	local cell = WorldConfig.sellBoxCell
	local box = PlotSpace.cellFrame(plotId, cell.x, cell.y, cell.z).Position
	return state:GetAttribute("OwnerUserId") == localPlayer.UserId
		and (at - box).Magnitude <= EconomyConfig.sellBoxReachStuds
end

local function sellRate(): number?
	if isAt("ResourceExchange") then
		return EconomyConfig.exchangeRate
	end
	return if atSellBox() then EconomyConfig.sellBoxRate else nil
end

local function refresh()
	local tab = panel.current()
	if tab then
		for _, update in refreshers[tab] do
			update()
		end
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

local function onRefresh(tab: string, update: () -> ())
	refreshers[tab] = refreshers[tab] or {}
	table.insert(refreshers[tab], update)
end

local function buildItems(tab: MenuPanel.Tab)
	tab.heading("Your tools")
	for _, entry in ToolCatalog do
		local row = tab.row(entry.id, nil, {
			{
				name = "Use",
				colorHex = palette.leafLight,
				press = function()
					NetworkController.send("EquipTool", entry.id)
				end,
			},
		})
		onRefresh("Items", function()
			local level = localPlayer:GetAttribute(`Tool_{entry.id}`) :: number?
			row.setVisible(level ~= nil)
			if level then
				local power = Progression.toolPower(entry, level)
				local inUse = localPlayer:GetAttribute("EquippedTool") == entry.id
				row.setText(entry.displayName, `Level {level}. Power {power}.`)
				row.setButton(
					"Use",
					if entry.kind ~= "Dig" then nil elseif inUse then "In use" else "Use",
					not inUse
				)
			end
		end)
	end

	for _, group in { "Resource", "Haul" } do
		local title = tab.heading("")
		onRefresh("Items", function()
			title.Text = if group == "Resource"
				then `Resources for building. Your bunker stores {number("StorageCapacity")} of each`
				else `Rock and ore to sell. Backpack {number("BackpackUsed")}/{number(
					"BackpackCapacity"
				)}`
		end)
		for _, material in MaterialCatalog do
			if material.group ~= group then
				continue
			end
			local row = tab.row(material.id, material.colorHex, {
				{
					name = "Discard",
					colorHex = palette.concrete,
					press = function()
						NetworkController.send("DiscardMaterial", material.id)
					end,
				},
			})
			onRefresh("Items", function()
				local count = carried(material.id)
				local extra = math.max(0, count - number("StorageCapacity"))
				row.setVisible(count > 0 or group == "Resource")
				row.setText(
					`{count} {material.displayName}`,
					if group == "Resource" and extra > 0
						then `{extra} did not fit and take backpack space`
						else ""
				)
				row.setButton("Discard", if count > 0 then "Discard" else nil, true)
			end)
		end
	end
end

local function rewardText(reward: ProgressionConfig.Reward): string
	local text = Progression.costText({ cash = reward.cash, materials = reward.materials })
	return `{text} and {reward.xp} XP`
end

local function buildBunker(tab: MenuPanel.Tab)
	local levelRow = tab.row("Level", nil, {})
	onRefresh("Bunker", function()
		local level, into = Progression.levelFor(number("Xp"))
		local needed = Progression.xpForNext(level)
		levelRow.setText(
			`Level {level}`,
			if needed
				then `{into}/{needed} XP. Dig and build to earn more.`
				else "The highest level"
		)
		levelRow.setProgress(if needed then into / needed else 1)
	end)

	local tierRow = tab.row("Tier", nil, {
		{
			name = "Upgrade",
			colorHex = palette.hazard,
			press = function()
				NetworkController.send("UpgradeBunker")
			end,
		},
	})
	onRefresh("Bunker", function()
		local index = math.max(1, number("BunkerTier"))
		local tier, nextTier = BunkerTierCatalog[index], BunkerTierCatalog[index + 1]
		if not nextTier then
			tierRow.setText(`Your bunker: {tier.displayName}`, "There is nothing better.")
			tierRow.setButton("Upgrade", nil, false)
			return
		end
		local cost = { cash = nextTier.cash, materials = nextTier.materials }
		local needs: { string } = { Progression.costText(cost) }
		local ready = canPay(cost)
		if Progression.levelFor(number("Xp")) < nextTier.playerLevel then
			table.insert(needs, `level {nextTier.playerLevel}`)
			ready = false
		end
		if number("Stat_deepestLayer") < nextTier.layer then
			table.insert(needs, `digging to layer {nextTier.layer}`)
			ready = false
		end
		tierRow.setText(
			`Your bunker: {tier.displayName}`,
			`{nextTier.displayName}: backpack {nextTier.backpackCapacity}, storage {nextTier.storagePerResource}, `
				.. `{nextTier.maxStructures} structures and new things to build. Needs {table.concat(
					needs,
					", "
				)}.`
		)
		tierRow.setButton("Upgrade", "Upgrade", ready)
	end)

	local repairRow = tab.row("Repairs", nil, {
		{
			name = "Repair",
			colorHex = palette.hazard,
			press = function()
				NetworkController.send("RepairAll")
			end,
		},
	})
	onRefresh("Bunker", function()
		local count, price = number("RepairCount"), number("RepairPrice")
		repairRow.setText(
			if count > 0 then `{plural(count, "damaged structure")}` else "Nothing is damaged",
			if count > 0
				then `Repair everything for ${price}, or mend it for free with a Repair Wrench.`
				else "Disasters wear bunkers down. Repair them here or with a Repair Wrench."
		)
		repairRow.setButton(
			"Repair",
			if count > 0 then "Repair all" else nil,
			number("Cash") >= price
		)
	end)

	local dailyRow = tab.row("Daily", nil, {
		{
			name = "Claim",
			colorHex = palette.leafLight,
			press = function()
				NetworkController.send("ClaimDaily")
			end,
		},
	})
	onRefresh("Bunker", function()
		local rewards = ProgressionConfig.dailyRewards
		local reward = rewards[number("DailyClaims") % #rewards + 1]
		local ready = number("DailyDay") < os.time() // SECONDS_PER_DAY
		dailyRow.setText(
			if ready then "Daily reward" else "Tomorrow's reward",
			`{rewardText(reward)}. Missing a day loses nothing.`
		)
		dailyRow.setButton("Claim", if ready then "Claim" else nil, true)
	end)

	tab.heading("Achievements")
	for _, entry in ProgressionConfig.achievements do
		local row = tab.row(entry.id, nil, {})
		onRefresh("Bunker", function()
			local done = localPlayer:GetAttribute(`Achievement_{entry.id}`) == true
			local value = math.min(entry.goal, number(`Stat_{entry.stat}`))
			row.setText(
				if done then `{entry.displayName} (done)` else entry.displayName,
				if done
					then entry.description
					else `{entry.description}: {value}/{entry.goal}. {rewardText(entry.reward)}`
			)
			row.setProgress(if done then nil else value / entry.goal)
		end)
	end
end

local function buildTools(tab: MenuPanel.Tab)
	local place = tab.heading("")
	onRefresh("Tools", function()
		place.Text = if isAt("ToolShop")
			then "Welcome to the Tool Shop"
			else "Visit the Tool Shop in the hub to buy and upgrade"
	end)
	for _, entry in ToolCatalog do
		local row = tab.row(entry.id, nil, {
			{
				name = "Buy",
				colorHex = palette.hazard,
				press = function()
					NetworkController.send("BuyTool", entry.id)
				end,
			},
			{
				name = "Upgrade",
				colorHex = palette.leafLight,
				press = function()
					NetworkController.send("UpgradeTool", entry.id)
				end,
			},
		})
		onRefresh("Tools", function()
			local level = localPlayer:GetAttribute(`Tool_{entry.id}`) :: number?
			local here = isAt("ToolShop")
			row.setVisible(level ~= nil or entry.forSale)
			if not level then
				local cost = { cash = entry.price, materials = entry.materials }
				local locked = Progression.levelFor(number("Xp")) < entry.unlockLevel
				row.setText(
					entry.displayName,
					`{entry.description} Power {entry.power}. Costs {Progression.costText(cost)}.`
				)
				row.setButton("Upgrade", nil, false)
				row.setButton(
					"Buy",
					if locked then `Level {entry.unlockLevel}` else "Buy",
					here and not locked and canPay(cost)
				)
				return
			end
			row.setButton("Buy", nil, false)
			local cost = Progression.toolUpgrade(entry, level)
			local power = Progression.toolPower(entry, level)
			row.setText(
				`{entry.displayName}, level {level}/{ToolUpgradeConfig.maxLevel}`,
				if cost
					then `Power {power}, then {Progression.toolPower(entry, level + 1)}. Costs {Progression.costText(
						cost
					)}.`
					else `Power {power}. Fully upgraded.`
			)
			row.setButton(
				"Upgrade",
				if cost then "Upgrade" else nil,
				here and cost ~= nil and canPay(cost)
			)
		end)
	end
end

local function buildTrade(tab: MenuPanel.Tab)
	local place = tab.heading("")
	onRefresh("Trade", function()
		place.Text = if isAt("ResourceExchange")
			then "The Resource Exchange pays full price"
			elseif
				atSellBox()
			then `Your Sell Box pays {EconomyConfig.sellBoxRate * 100}% of the price`
			else "Sell at the Sell Box in your bunker, or for more at the Resource Exchange"
	end)

	local all = tab.row("SellHaul", nil, {
		{
			name = "Sell",
			colorHex = palette.hazard,
			press = function()
				NetworkController.send("SellHaul")
			end,
		},
	})
	onRefresh("Trade", function()
		local full, pieces = 0, 0
		for _, material in MaterialCatalog do
			if material.group == "Haul" then
				full += material.sellPrice * carried(material.id)
				pieces += carried(material.id)
			end
		end
		local rate = sellRate()
		local cash = math.floor(full * (rate or EconomyConfig.exchangeRate))
		all.setText(
			"All rock and ore",
			if pieces > 0 then plural(pieces, "piece") else "Nothing to sell"
		)
		all.setButton("Sell", `Sell for ${cash}`, rate ~= nil and cash > 0)
	end)

	for _, material in MaterialCatalog do
		local row = tab.row(material.id, material.colorHex, {
			{
				name = "Sell",
				colorHex = palette.lamp,
				press = function()
					local count = math.min(EconomyConfig.maxTradeCount, carried(material.id))
					if count > 0 then
						NetworkController.send("SellMaterial", material.id, count)
					end
				end,
			},
			{
				name = "Buy",
				colorHex = palette.leafLight,
				press = function()
					NetworkController.send("BuyMaterial", material.id, 1)
				end,
			},
			{
				name = "BuyMany",
				colorHex = palette.leafLight,
				press = function()
					NetworkController.send("BuyMaterial", material.id, BUY_MANY)
				end,
			},
		})
		onRefresh("Trade", function()
			local count = carried(material.id)
			local rate = sellRate()
			local forSale = material.buyPrice > 0
			row.setVisible(forSale or count > 0)
			row.setText(
				`{count} {material.displayName}`,
				if forSale
					then `Sells for ${material.sellPrice}, costs ${material.buyPrice}`
					else `Sells for ${material.sellPrice}`
			)
			local worth = Progression.saleValue(material, count, rate or EconomyConfig.exchangeRate)
			row.setButton(
				"Sell",
				if count > 0 then `Sell all ${worth}` else nil,
				rate ~= nil and worth > 0
			)
			local here = isAt("ResourceExchange")
			local cash = number("Cash")
			row.setButton(
				"Buy",
				if forSale then "Buy 1" else nil,
				here and cash >= material.buyPrice
			)
			row.setButton(
				"BuyMany",
				if forSale then `Buy {BUY_MANY}` else nil,
				here and cash >= material.buyPrice * BUY_MANY
			)
		end)
	end

	tab.heading("Smelting, at the Resource Exchange")
	for _, recipe in EconomyConfig.recipes do
		local row = tab.row(recipe.id, nil, {
			{
				name = "Make",
				colorHex = palette.leafLight,
				press = function()
					NetworkController.send("Refine", recipe.id, 1)
				end,
			},
		})
		onRefresh("Trade", function()
			local cost = { cash = 0, materials = recipe.takes }
			local made = Progression.costText({ cash = 0, materials = recipe.gives })
			row.setText(recipe.displayName, `{Progression.costText(cost)} makes {made}`)
			row.setButton("Make", "Make", isAt("ResourceExchange") and canPay(cost))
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

local function open(tab: string)
	BuildController.stop()
	panel.open(tab)
	if DeviceController.current() == "Gamepad" then
		GuiService.SelectedObject = panel.firstButton()
	end
end

local function toggle(tab: string)
	if panel.current() == tab then
		panel.close()
	else
		open(tab)
	end
end

local function bindKeys()
	local context = Instance.new("InputContext")
	context.Name = "MenuInput"
	context.Priority = INPUT_PRIORITY
	local function bind(name: string, keys: { Enum.KeyCode }, press: () -> ())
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
	bind("Menu", { Enum.KeyCode.M, Enum.KeyCode.DPadDown }, function()
		if panel.current() then
			panel.close()
		else
			open("Bunker")
		end
	end)
	bind("CloseMenu", { Enum.KeyCode.ButtonB }, function()
		if panel.current() then
			panel.close()
		end
	end)
	context.Parent = ReplicatedStorage
end

function MenuController.Start()
	panel = MenuPanel.new(localPlayer:WaitForChild("PlayerGui"), function()
		local isOpen = panel.current() ~= nil
		if not isOpen then
			openedAt = nil
			GuiService.SelectedObject = nil
		end
		setChatFolded(isOpen)
		refresh()
	end)
	buildItems(panel.addTab("Items", "Items"))
	buildBunker(panel.addTab("Bunker", "Bunker"))
	onRefresh("Systems", SystemsController.buildTab(panel.addTab("Systems", "Systems")))
	buildTools(panel.addTab("Tools", "Tools"))
	buildTrade(panel.addTab("Trade", "Trade"))

	HudController.onBackpackPressed(function()
		toggle("Items")
	end)
	SystemsController.onPressed(function()
		toggle("Systems")
	end)
	HudController.onCloseMenus(function()
		panel.close()
	end)
	HudController.addButton("MenuToggle", "Menu", palette.cream).Activated:Connect(function()
		if panel.current() then
			panel.close()
		else
			open("Bunker")
		end
	end)
	bindKeys()

	localPlayer.AttributeChanged:Connect(refreshSoon)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local tab = TAB_OF_STATION[prompt:GetAttribute("Station") :: string]
		if not tab then
			return
		end
		local plotId = prompt:GetAttribute("OwnerPlotId")
		if plotId and not atSellBox() then
			HudController.say("Only the owner can sell here", "Bad")
			return
		end
		open(tab)
		openedAt = prompt
	end)
	-- Walking away from a shop closes what it opened.
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if prompt ~= openedAt then
			return
		end
		local at = position()
		local part = prompt.Parent
		local isNear = at ~= nil
			and part ~= nil
			and part:IsA("BasePart")
			and (at - part.Position).Magnitude <= prompt.MaxActivationDistance
		if not isNear then
			panel.close()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(PLACE_CHECK_SECONDS)
			refresh()
		end
	end)
end

return MenuController
