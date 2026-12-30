--!strict
-- What must hold when something goes wrong or somebody cheats: guards, policy answers and every message that
-- a client may send.

local MonetizationConfig = require("../../src/shared/Config/MonetizationConfig")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")
local Policy = require("../../src/server/Monetization/Policy")
local RemoteDefinitions = require("../../src/shared/Net/RemoteDefinitions")
local BuildCost = require("../../src/shared/Util/BuildCost")
local Guard = require("../../src/shared/Util/Guard")

local NAN = 0 / 0

-- What a cheater might put in any place of any message.
local GARBAGE: { any } = {
	NAN,
	math.huge,
	-math.huge,
	1e300,
	0.5,
	-1,
	"",
	string.rep("x", 100000),
	{},
	{ id = "Wood" },
	newproxy(true),
	function() end,
	false,
}

return {
	["a guard reports a failure and carries on"] = function()
		local reports: { string } = {}
		local before = Guard.report
		Guard.report = function(message: string)
			table.insert(reports, message)
		end
		local sum = 0
		for i = 1, 3 do
			local ok = Guard.call("adding", function(value: number)
				assert(value ~= 2, "two is broken")
				sum += value
			end, i)
			assert(ok == (i ~= 2))
		end
		Guard.report = before
		assert(sum == 4, "the others were not reached")
		assert(#reports == 1 and string.find(reports[1], "two is broken") ~= nil)
		assert(string.find(reports[1], "adding") ~= nil, "it does not say where")
	end,

	["only a clear yes allows trading"] = function()
		assert(Policy.allowsTrading({ IsPaidItemTradingAllowed = true }))
		for _, answer in
			{
				{},
				{ IsPaidItemTradingAllowed = false },
				{ IsPaidItemTradingAllowed = "true" },
				"yes",
				true,
			} :: { any }
		do
			assert(not Policy.allowsTrading(answer))
		end
		assert(not Policy.allowsTrading(nil))
	end,

	["no message accepts garbage, and none breaks on it"] = function()
		for name, definition in RemoteDefinitions do
			assert(definition.burst > 0 and definition.perSecond > 0, `{name} has no limit`)
			for _, value in GARBAGE do
				for places = 1, 7 do
					local arguments = table.create(places, value)
					local accepted = definition.validate(table.unpack(arguments, 1, places))
					-- Small whole numbers and switches can be fine. Whether they may do it is up to the handler.
					if accepted then
						assert(
							value == -1 or value == false,
							`{name} accepts {places} times {type(value)}`
						)
					end
				end
			end
			-- Each place on its own, among values that are fine.
			for _, fine in { 1, "Wood", true } :: { any } do
				for _, value in GARBAGE do
					for place = 1, 6 do
						local arguments: { any } = table.create(6, fine)
						arguments[place] = value
						for count = place, 6 do
							definition.validate(table.unpack(arguments, 1, count))
						end
					end
				end
			end
			assert(not definition.validate(table.unpack(table.create(50, 1))), `{name} takes 50`)
		end
	end,

	["what a structure cost adds up"] = function()
		for _, structure in StructureCatalog do
			local place = BuildCost.place(structure)
			assert(BuildCost.total(structure, 1).cash == place.cash)
			local step = BuildCost.upgrade(structure, 1)
			if step then
				assert(BuildCost.total(structure, 2).cash == place.cash + step.cash)
			end
			for tier = 1, 3 do
				assert(
					BuildCost.refund(structure, tier).cash <= BuildCost.total(structure, tier).cash
				)
			end
		end
	end,

	["nothing for sale depends on luck without saying so"] = function()
		local kinds = {
			Cash = true,
			Materials = true,
			DigBoost = true,
			ResourceBoost = true,
			ServerBoost = true,
			RepairKit = true,
			Quests = true, -- StoreController names the quests before the purchase.
		}
		for _, offer in MonetizationConfig.offers do
			assert(#offer.benefits > 0 and offer.fine ~= "", offer.key)
			-- A new kind has to be checked against Roblox's rules for paid random items first.
			assert(not offer.reward or kinds[offer.reward.kind], offer.key)
		end
	end,
}
