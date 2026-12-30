--!strict
-- The player's bunker: its tier, the next one, and repairs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BunkerTierCatalog = require(Shared.Config.BunkerTierCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local Progression = require(Shared.Util.Progression)
local BunkerReadings = require(script.Parent.Parent.BunkerReadings)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local color = UiTheme.color
local number = PlayerState.number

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
	tab.heading("Your bunker now")
	local setTile = tab.tiles({
		"Structures",
		"Deepest layer",
		"Solid",
		"Backpack",
		"Stores of each",
		"Machines in trouble",
	})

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
