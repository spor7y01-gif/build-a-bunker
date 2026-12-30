--!strict
-- The tool shop. It can be read anywhere, but selling happens at the shop in the hub.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ToolCatalog = require(Shared.Config.ToolCatalog)
local ToolUpgradeConfig = require(Shared.Config.ToolUpgradeConfig)
local UiTheme = require(Shared.Config.UiTheme)
local Progression = require(Shared.Util.Progression)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

return function(tab: MenuPanel.Tab): () -> ()
	local place = tab.heading("")
	local rows: { [string]: MenuPanel.Row } = {}
	for _, entry in ToolCatalog do
		local row = tab.row(entry.id, nil, {
			{
				name = "Buy",
				colorHex = color.accent,
				press = function()
					NetworkController.send("BuyTool", entry.id)
				end,
			},
			{
				name = "Upgrade",
				colorHex = color.positive,
				press = function()
					NetworkController.send("UpgradeTool", entry.id)
				end,
			},
		})
		row.addPicture("Tool", entry.id)
		rows[entry.id] = row
	end

	return function()
		local here = PlayerState.isAt("ToolShop")
		place.Text = if here
			then "Welcome to the Tool Shop"
			else "Visit the Tool Shop in the hub to buy and upgrade"
		for _, entry in ToolCatalog do
			local row = rows[entry.id]
			local level = localPlayer:GetAttribute(`Tool_{entry.id}`) :: number?
			row.setVisible(level ~= nil or entry.forSale)
			if not level then
				local cost = { cash = entry.price, materials = entry.materials }
				local locked = PlayerState.level() < entry.unlockLevel
				row.setText(
					entry.displayName,
					`{entry.description} Power {entry.power}. Costs {Progression.costText(cost)}.`
				)
				row.setButton("Upgrade", nil, false)
				row.setButton(
					"Buy",
					if locked then `Level {entry.unlockLevel}` else "Buy",
					here and not locked and PlayerState.canPay(cost)
				)
				continue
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
				here and cost ~= nil and PlayerState.canPay(cost)
			)
		end
	end
end
