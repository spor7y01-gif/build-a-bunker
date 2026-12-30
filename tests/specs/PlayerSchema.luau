--!strict
local PlayerSchema = require("../../src/server/Data/PlayerSchema")

local function addGems(data: any)
	data.gems = 0
end
local function renameCash(data: any)
	data.money, data.cash = data.cash, nil
end

return {
	["a new player is already current"] = function()
		local data = PlayerSchema.newPlayer(50, "RustyShovel", 1)
		assert(PlayerSchema.migrate(data))
		assert(data.version == PlayerSchema.CURRENT_VERSION and data.cash == 50)
	end,

	["migrations run in order from the saved version"] = function()
		local steps = { addGems, renameCash }
		local old: any = { version = 1, cash = 5 }
		assert(PlayerSchema.migrate(old, steps))
		assert(old.version == 3 and old.gems == 0 and old.money == 5 and old.cash == nil)

		local newer: any = { version = 2, cash = 5 }
		assert(PlayerSchema.migrate(newer, steps))
		assert(newer.gems == nil and newer.money == 5, "ran a step it had already passed")
	end,

	["version 1 gets an empty layout and keeps its digging"] = function()
		local old: any = {
			version = 1,
			bunkers = { { seed = 9, excavated = "ff", structures = {} } },
		}
		assert(PlayerSchema.migrate(old))
		local bunker = old.bunkers[1]
		assert(bunker.layout == "" and bunker.structures == nil)
		assert(bunker.seed == 9 and bunker.excavated == "ff")
	end,

	["unreadable or newer saves are refused"] = function()
		for _, bad in { {}, "x", { version = 0 }, { version = 1.5 }, { version = 99 } } :: { any } do
			assert(not PlayerSchema.migrate(bad), "accepted a bad save")
		end
	end,
}
