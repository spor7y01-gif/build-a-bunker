--!strict
-- The player's bunker: its tier, the next one, repairs, their other bunker and blueprints.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BunkerTierCatalog = require(Shared.Config.BunkerTierCatalog)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local UiTheme = require(Shared.Config.UiTheme)
local Blueprint = require(Shared.Util.Blueprint)
local Entitlements = require(Shared.Util.Entitlements)
local Progression = require(Shared.Util.Progression)
local BunkerReadings = require(script.Parent.Parent.BunkerReadings)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local color = UiTheme.color
local number = PlayerState.number
local localPlayer = Players.LocalPlayer

local MOST_BLUEPRINTS = 0
for _, offer in MonetizationConfig.offers do
	MOST_BLUEPRINTS += if offer.grants then offer.grants.blueprints or 0 else 0
end

return function(tab: MenuPanel.Tab): () -> ()
	local levelRow = tab.row("Level", nil, {})
	local tierRow = tab.row("Tier", nil, {
		{
			name = "Upgrade",
			colorHex = color.accent,
			press = function()
				NetworkController.send("UpgradeBunker")
			end,
		},
	})
	local repairRow = tab.row("Repairs", nil, {
		{
			name = "Repair",
			colorHex = color.accent,
			press = function()
				NetworkController.send("RepairAll")
			end,
		},
	})
	local kitRow = tab.row("RepairKit", nil, {
		{
			name = "UseKit",
			colorHex = color.accent,
			press = function()
				NetworkController.send("UseRepairKit")
			end,
		},
	})
	local otherRow = tab.row("OtherBunker", nil, {
		{
			name = "Open",
			colorHex = color.neutral,
			press = function()
				NetworkController.send("OpenBunker", if number("ActiveBunker") == 2 then 1 else 2)
			end,
		},
	})
	tab.heading("Your bunker now")
	local setTile = tab.tiles({
		"Structures",
		"Deepest layer",
		"Solid",
		"Backpack",
		"Stores of each",
		"Machines in trouble",
	})

	-- Only for those who have the pass, so that nobody meets locked buttons here.
	local blueprintHeading = tab.heading("Blueprints")
	local blueprintNote = tab.note(
		`Stand in the middle of a room. A blueprint holds {Blueprint.SIDE} by {Blueprint.SIDE} blocks around `
			.. "you on one layer. Building one costs what its pieces cost, and you can undo it in build mode."
	)
	local blueprintRows: { MenuPanel.Row } = {}
	for index = 1, MOST_BLUEPRINTS do
		blueprintRows[index] = tab.row(`Blueprint{index}`, nil, {
			{
				name = "Save",
				colorHex = color.neutral,
				press = function()
					NetworkController.send("SaveBlueprint", index)
				end,
			},
			{
				name = "Build",
				colorHex = color.positive,
				press = function()
					NetworkController.send("BuildBlueprint", index)
				end,
			},
		})
	end

	local function updateExtras(damaged: number)
		local kits = number("RepairKits")
		kitRow.setVisible(kits > 0)
		kitRow.setText(
			PlayerState.plural(kits, "repair kit"),
			"One kit mends everything in this bunker at once."
		)
		kitRow.setButton("UseKit", "Use one", damaged > 0)

		local other = if number("ActiveBunker") == 2 then 1 else 2
		local otherTier = BunkerTierCatalog[number(`Bunker{other}Tier`)]
		otherRow.setVisible(number("BunkerSlots") > 1 or other == 1)
		otherRow.setText(
			if otherTier
				then `Your other bunker: {otherTier.displayName}`
				else "You have room for a second bunker",
			"Only one is open at a time. The one you leave is saved as it is."
		)
		local switching = localPlayer:GetAttribute("SwitchingBunker") == true
		otherRow.setButton(
			"Open",
			if switching then "Opening" elseif otherTier then "Go there" else "Start it",
			not switching
		)

		local owned: { [string]: boolean } = {}
		for _, offer in MonetizationConfig.offers do
			owned[offer.key] = localPlayer:GetAttribute(`Pass_{offer.key}`) == true
		end
		local places = Entitlements.sum(owned).blueprints
		blueprintHeading.Visible = places > 0
		blueprintNote.Visible = places > 0
		for index, row in blueprintRows do
			row.setVisible(index <= places)
			local pieces = number(`Blueprint_{index}`)
			row.setText(
				`Blueprint {index}`,
				if pieces > 0 then PlayerState.plural(pieces, "piece") else "Empty"
			)
			row.setButton("Save", if pieces > 0 then "Replace" else "Save this room", true)
			row.setButton("Build", if pieces > 0 then "Build here" else nil, true)
		end
	end

	return function()
		local level, into = Progression.levelFor(number("Xp"))
		local needed = Progression.xpForNext(level)
		levelRow.setText(
			`Level {level}`,
			if needed
				then `{into}/{needed} XP. Dig and build to earn more.`
				else "The highest level"
		)
		levelRow.setProgress(if needed then into / needed else 1, color.good)

		local index = math.max(1, number("BunkerTier"))
		local tier, nextTier = BunkerTierCatalog[index], BunkerTierCatalog[index + 1]
		if nextTier then
			local cost = { cash = nextTier.cash, materials = nextTier.materials }
			local needs: { string } = { Progression.costText(cost) }
			local ready = PlayerState.canPay(cost)
			if level < nextTier.playerLevel then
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
		else
			tierRow.setText(`Your bunker: {tier.displayName}`, "There is nothing better.")
			tierRow.setButton("Upgrade", nil, false)
		end

		local count, price = number("RepairCount"), number("RepairPrice")
		repairRow.setText(
			if count > 0
				then PlayerState.plural(count, "damaged structure")
				else "Nothing is damaged",
			if count > 0
				then `Repair everything for ${price}, or mend it for free with a Repair Wrench.`
				else "Disasters wear bunkers down. Repair them here or with a Repair Wrench."
		)
		repairRow.setButton(
			"Repair",
			if count > 0 then "Repair all" else nil,
			number("Cash") >= price
		)

		updateExtras(count)

		local plotId = BunkerReadings.ownPlot()
		local contents = if plotId then BunkerReadings.contents(plotId) else nil
		local structures = contents and contents:FindFirstChild("Structures")
		local built = if structures then #structures:GetChildren() else 0
		setTile("Structures", `{built}/{tier.maxStructures}`)
		setTile("Deepest layer", tostring(math.max(1, number("Stat_deepestLayer"))))
		setTile(
			"Solid",
			if contents and contents:GetAttribute("Sys_Integrity")
				then `{BunkerReadings.number(contents, "Integrity")}%`
				else "-"
		)
		setTile("Backpack", `{number("BackpackUsed")}/{number("BackpackCapacity")}`)
		setTile("Stores of each", tostring(number("StorageCapacity")))
		setTile(
			"Machines in trouble",
			tostring(if contents then BunkerReadings.number(contents, "Faults") else 0)
		)
	end
end
