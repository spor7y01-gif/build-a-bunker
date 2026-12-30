--!strict
-- Selling, buying and smelting. The place the player stands in decides the price.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local MaterialCatalog = require(Shared.Config.MaterialCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local Progression = require(Shared.Util.Progression)
local NetworkController = require(script.Parent.Parent.Controllers.NetworkController)
local PlayerState = require(script.Parent.Parent.PlayerState)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

local BUY_MANY = 5

local color = UiTheme.color
local carried = PlayerState.carried

return function(tab: MenuPanel.Tab): () -> ()
	local place = tab.heading("")
	local all = tab.row("SellHaul", nil, {
		{
			name = "Sell",
			colorHex = color.accent,
			press = function()
				NetworkController.send("SellHaul")
			end,
		},
	})
	local rows: { [string]: MenuPanel.Row } = {}
	for _, material in MaterialCatalog do
		rows[material.id] = tab.row(material.id, material.colorHex, {
			{
				name = "Sell",
				colorHex = color.accent,
				press = function()
					local count = math.min(EconomyConfig.maxTradeCount, carried(material.id))
					if count > 0 then
						NetworkController.send("SellMaterial", material.id, count)
					end
				end,
			},
			{
				name = "Buy",
				colorHex = color.positive,
				press = function()
					NetworkController.send("BuyMaterial", material.id, 1)
				end,
			},
			{
				name = "BuyMany",
				colorHex = color.positive,
				press = function()
					NetworkController.send("BuyMaterial", material.id, BUY_MANY)
				end,
			},
		})
	end
	tab.heading("Smelting, at the Resource Exchange")
	local recipes: { [string]: MenuPanel.Row } = {}
	for _, recipe in EconomyConfig.recipes do
		recipes[recipe.id] = tab.row(recipe.id, nil, {
			{
				name = "Make",
				colorHex = color.positive,
				press = function()
					NetworkController.send("Refine", recipe.id, 1)
				end,
			},
		})
	end

	return function()
		local here = PlayerState.isAt("ResourceExchange")
		local rate = PlayerState.sellRate()
		local cash = PlayerState.number("Cash")
		place.Text = if here
			then "The Resource Exchange pays full price"
			elseif rate then `Your Sell Box pays {rate * 100}% of the price`
			else "Sell at the Sell Box in your bunker, or for more at the Resource Exchange"

		local full, pieces = 0, 0
		for _, material in MaterialCatalog do
			local count = carried(material.id)
			if material.group == "Haul" then
				full += material.sellPrice * count
				pieces += count
			end
			local row = rows[material.id]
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
		end
		local worth = math.floor(full * (rate or EconomyConfig.exchangeRate))
		all.setText(
			"All rock and ore",
			if pieces > 0 then PlayerState.plural(pieces, "piece") else "Nothing to sell"
		)
		all.setButton("Sell", `Sell for ${worth}`, rate ~= nil and worth > 0)

		for _, recipe in EconomyConfig.recipes do
			local cost = { cash = 0, materials = recipe.takes }
			local made = Progression.costText({ cash = 0, materials = recipe.gives })
			local row = recipes[recipe.id]
			row.setText(recipe.displayName, `{Progression.costText(cost)} makes {made}`)
			row.setButton("Make", "Make", here and PlayerState.canPay(cost))
		end
	end
end
