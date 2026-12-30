--!strict
-- What the player owns and carries.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MaterialCatalog = require(Shared.Config.MaterialCatalog)
local ToolCatalog = require(Shared.Config.ToolCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local Progression = require(Shared.Util.Progression)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local color = UiTheme.color
local localPlayer = Players.LocalPlayer

return function(tab: MenuPanel.Tab): () -> ()
	local updates: { () -> () } = {}

	tab.heading("Your tools")
	for _, entry in ToolCatalog do
		local row = tab.row(entry.id, nil, {
			{
				name = "Use",
				colorHex = color.positive,
				press = function()
					NetworkController.send("EquipTool", entry.id)
				end,
			},
		})
		row.addPicture("Tool", entry.id)
		table.insert(updates, function()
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
		local empty = tab.note("Your backpack has nothing to sell. Dig to fill it.")
		table.insert(updates, function()
			title.Text = if group == "Resource"
				then `Resources for building. Your bunker stores {PlayerState.number(
					"StorageCapacity"
				)} of each`
				else `Rock and ore to sell. Backpack {PlayerState.number("BackpackUsed")}/{PlayerState.number(
					"BackpackCapacity"
				)}`
			local pieces = 0
			for _, material in MaterialCatalog do
				if material.group == group then
					pieces += PlayerState.carried(material.id)
				end
			end
			empty.Visible = group == "Haul" and pieces == 0
		end)
		for _, material in MaterialCatalog do
			if material.group ~= group then
				continue
			end
			local row = tab.row(material.id, material.colorHex, {
				{
					name = "Discard",
					colorHex = color.neutral,
					press = function()
						NetworkController.send("DiscardMaterial", material.id)
					end,
				},
			})
			table.insert(updates, function()
				local count = PlayerState.carried(material.id)
				local extra = math.max(0, count - PlayerState.number("StorageCapacity"))
				row.setVisible(count > 0 or group == "Resource")
				row.setText(
					`{count} {material.displayName}`,
					if group == "Resource" and extra > 0
						then `{extra} did not fit and take backpack space`
						else material.description
				)
				row.setButton("Discard", if count > 0 then "Discard all" else nil, true)
			end)
		end
	end

	return function()
		for _, update in updates do
			update()
		end
	end
end
