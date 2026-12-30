--!strict
-- The optional purchases, from ProductCatalog. Nothing here opens by itself.
--
-- Phase 7 connects it: call Shop.connect with a Store that knows live prices, what the player owns, and
-- how to start a purchase through MarketplaceService. Until then every item says that it is not on sale.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProductCatalog = require(Shared.Config.ProductCatalog)
local UiTheme = require(Shared.Config.UiTheme)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)

export type Offer = {
	label: string, -- On the button, such as a live price or "Owned".
	canBuy: boolean,
}
export type Store = {
	offerOf: (product: ProductCatalog.Product) -> Offer,
	buy: (product: ProductCatalog.Product) -> (),
}

local color = UiTheme.color

local Shop = {}

local store: Store? = nil

function Shop.connect(new: Store)
	store = new
end

function Shop.build(tab: MenuPanel.Tab): () -> ()
	tab.heading("Everything here is optional")
	local note = tab.note("")
	local rows: { [string]: MenuPanel.Row } = {}
	for _, group in { "GamePass", "DeveloperProduct" } do
		tab.heading(if group == "GamePass" then "Yours forever" else "Used up")
		for _, product in ProductCatalog do
			if product.kind ~= group then
				continue
			end
			rows[product.key] = tab.row(product.key, nil, {
				{
					name = "Buy",
					colorHex = color.neutral,
					press = function()
						if store then
							store.buy(product)
						end
					end,
				},
			})
		end
	end

	return function()
		note.Text = "You can reach every tool, structure, layer and disaster without it."
			.. (if store then "" else " Nothing is on sale yet.")
		for _, product in ProductCatalog do
			local row = rows[product.key]
			row.setText(product.displayName, product.disclosure)
			-- An id of 0 does not exist on Roblox, so it can never be bought.
			local offer: Offer = if store and product.robloxId > 0
				then store.offerOf(product)
				else { label = "Not on sale", canBuy = false }
			row.setButton("Buy", offer.label, offer.canBuy)
		end
	end
end

return Shop
