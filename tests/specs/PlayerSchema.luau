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
			ownedTools = { "RustyShovel" },
			bunkers = { { seed = 9, excavated = "ff", structures = {} } },
		}
		assert(PlayerSchema.migrate(old))
		local bunker = old.bunkers[1]
		assert(bunker.layout == "" and bunker.structures == nil)
		assert(bunker.seed == 9 and bunker.excavated == "ff")
	end,

	["version 2 keeps its tools, cash and bunker"] = function()
		local old: any = {
			version = 2,
			cash = 40,
			ownedTools = { "RustyShovel", "Pickaxe" },
			equippedTool = "Pickaxe",
			backpack = { Dirt = 3 },
			bunkers = { { seed = 9, excavated = "ff", layout = "1||" } },
			purchaseIds = {},
		}
		assert(PlayerSchema.migrate(old))
		assert(old.tools.RustyShovel == 1 and old.tools.Pickaxe == 1 and old.ownedTools == nil)
		assert(old.cash == 40 and old.backpack.Dirt == 3 and old.bunkers[1].tier == 1)
		-- Nothing a new player has may be missing from a migrated one.
		for field in PlayerSchema.newPlayer(0, "RustyShovel", 1) :: any do
			assert(old[field] ~= nil, `missing {field}`)
		end
	end,

	["version 3 gets a bunker without damage"] = function()
		local old: any = {
			version = 3,
			bunkers = { { seed = 9, excavated = "ff", layout = "1||", tier = 2 }, { seed = 1 } },
		}
		assert(PlayerSchema.migrate(old))
		assert(old.bunkers[1].wear == "" and old.bunkers[2].wear == "")
		assert(old.bunkers[1].layout == "1||" and old.bunkers[1].tier == 2)
	end,

	["version 4 gets stores and keeps its damage"] = function()
		local old: any = {
			version = 4,
			bunkers = { { seed = 9, excavated = "ff", layout = "1||", tier = 2, wear = "1:5" } },
		}
		assert(PlayerSchema.migrate(old))
		local bunker = old.bunkers[1]
		assert(bunker.wear == "1:5" and bunker.layout == "1||" and bunker.tier == 2)
		local new = PlayerSchema.newPlayer(0, "RustyShovel", 1).bunkers[1]
		for field, value in new.systems :: any do
			assert(bunker.systems[field] == value, field)
		end
		-- Nothing a new bunker has may be missing from a migrated one.
		for field in new :: any do
			assert(bunker[field] ~= nil, `missing {field}`)
		end
	end,

	["unreadable or newer saves are refused"] = function()
		for _, bad in { {}, "x", { version = 0 }, { version = 1.5 }, { version = 99 } } :: { any } do
			assert(not PlayerSchema.migrate(bad), "accepted a bad save")
		end
	end,
}
