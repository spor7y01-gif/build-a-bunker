--!strict
-- The premium shop: everything in MonetizationConfig, with what it gives in full. Nothing here opens by
-- itself, and pressing a card never starts a purchase. Only the button in the details does, and Roblox then
-- shows its own window with the price.
--
-- StoreController connects it to Roblox with Shop.connect.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local UiTheme = require(Shared.Config.UiTheme)
local Entitlements = require(Shared.Util.Entitlements)
local CatalogBrowser = require(script.Parent.Parent.Ui.CatalogBrowser)
local ItemPicture = require(script.Parent.Parent.Ui.ItemPicture)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)
local Widgets = require(script.Parent.Parent.Ui.Widgets)

type Offer = MonetizationConfig.Offer

export type State = {
	status: string, -- Under the picture, such as a live price or "Owned".
	statusColor: string,
	button: string,
	canBuy: boolean,
	note: string?, -- Why it cannot be bought, or what is left of it.
}
export type Store = {
	stateOf: (offer: Offer) -> State,
	buy: (offer: Offer) -> (),
	-- The shop is on screen, so prices should be up to date.
	opened: () -> (),
}

local CATEGORIES = { "Passes", "Supplies", "Boosts", "Services" }
local TITLES = {
	Passes = "Passes, yours for good",
	Supplies = "Supplies",
	Boosts = "Boosts for a while",
	Services = "Services",
}
local color = UiTheme.color
local CATEGORY_COLORS = {
	Passes = color.heading,
	Supplies = color.good,
	Boosts = color.info,
	Services = color.neutral,
}

local Shop = {}

local store: Store? = nil

function Shop.connect(new: Store)
	store = new
end

local function stateOf(offer: Offer): State
	if store then
		return store.stateOf(offer)
	end
	return {
		status = "Not on sale",
		statusColor = color.muted,
		button = "Not on sale",
		canBuy = false,
	}
end

function Shop.build(tab: MenuPanel.Tab): () -> ()
	local entries: { CatalogBrowser.Entry } = {}
	for _, offer in MonetizationConfig.offers do
		table.insert(entries, {
			key = offer.key,
			title = offer.displayName,
			colorHex = (CATEGORY_COLORS :: any)[offer.category],
			search = `{offer.displayName} {offer.description} {table.concat(offer.benefits, " ")}`,
			picture = function(parent: Instance): GuiObject
				return ItemPicture.new(parent, offer.pictures[1].kind, offer.pictures[1].id)
			end,
		})
	end
	local function find(key: string): Offer
		return assert(Entitlements.offer(key))
	end

	local refresh = CatalogBrowser.new(tab.page, {
		hint = "Search the shop",
		note = "Everything here is optional. You can reach every tool, layer and machine without it.",
		entries = entries,
		groupings = {
			{
				label = "kind",
				groupOf = function(key: string): (string, number)
					local category = find(key).category
					return (TITLES :: any)[category], table.find(CATEGORIES, category) or 0
				end,
			},
		},
		filters = {},
		statusOf = function(key: string): (string, string)
			local state = stateOf(find(key))
			return state.status, state.statusColor
		end,
		detailOf = function(key: string): CatalogBrowser.Detail
			local offer = find(key)
			local state = stateOf(offer)
			local facts = {}
			for index, benefit in offer.benefits do
				table.insert(facts, {
					label = if index == 1 then "You get" else "And",
					value = benefit,
				})
			end
			table.insert(facts, { label = "Good to know", value = offer.fine })
			if state.note then
				table.insert(facts, 1, { label = "Now", value = state.note })
			end
			return {
				title = offer.displayName,
				tag = if offer.kind == "GamePass"
					then "Pass, bought once"
					else "Can be bought again",
				colorHex = (CATEGORY_COLORS :: any)[offer.category],
				text = offer.description,
				facts = facts,
			}
		end,
		detailPicture = function(parent: Instance, key: string): GuiObject
			local offer = find(key)
			local group = Widgets.group(parent, "Pictures")
			-- Side by side in pairs, so that no picture is narrower than it is high.
			local columns = math.min(2, #offer.pictures)
			local rows = math.ceil(#offer.pictures / columns)
			for index, picture in offer.pictures do
				local holder = Widgets.group(group, picture.id)
				holder.Size = UDim2.fromScale(1 / columns, 1 / rows)
				holder.Position = UDim2.fromScale(
					((index - 1) % columns) / columns,
					(index - 1) // columns / rows
				)
				local object = ItemPicture.new(holder, picture.kind, picture.id)
				object.AnchorPoint = Vector2.new(0.5, 0.5)
				object.Position = UDim2.fromScale(0.5, 0.5)
				if object:IsA("ViewportFrame") then
					object.Size = UDim2.fromScale(1, 1)
				end
			end
			return group
		end,
		action = {
			labelOf = function(key: string): (string, boolean)
				local state = stateOf(find(key))
				return state.button, state.canBuy
			end,
			press = function(key: string)
				if store then
					store.buy(find(key))
				end
			end,
		},
	})
	return function()
		if store then
			store.opened()
		end
		refresh()
	end
end

return Shop
