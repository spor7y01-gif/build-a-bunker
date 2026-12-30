--!strict
-- Saving, with a store and a clock that misbehave on purpose.
local serde = require("@lune/serde")

local MemoryStore = require("../../src/server/Data/MemoryStore")
local PlayerSchema = require("../../src/server/Data/PlayerSchema")
local ProfileStore = require("../../src/server/Data/ProfileStore")
local SaveConfig = require("../../src/shared/Config/SaveConfig")

local KEY = "User_1"

local function setUp()
	local memory = MemoryStore.new(function(value: any): string
		return serde.encode("json", value)
	end, function(text: string): any
		return serde.decode("json", text)
	end)
	local time = 1000
	local waits: { number } = {}
	-- Runs once, at the next wait. It stands for what other servers do in the meantime.
	local meanwhile: (() -> ())? = nil
	local clock = {
		now = function(): number
			return time
		end,
		wait = function(seconds: number)
			table.insert(waits, seconds)
			time += seconds
			local run = meanwhile
			meanwhile = nil
			if run then
				run()
			end
		end,
		random = function(): number
			return 0.5
		end,
	}
	local world = {
		memory = memory,
		waits = waits,
		pass = function(seconds: number)
			time += seconds
		end,
		during = function(run: () -> ())
			meanwhile = run
		end,
		-- Every server has its own ProfileStore over the same data.
		server = function(): ProfileStore.ProfileStore
			return ProfileStore.new(memory.backend, clock, SaveConfig)
		end,
	}
	return world
end

local function fresh(): PlayerSchema.PlayerData
	return PlayerSchema.newPlayer(50, "RustyShovel", 7)
end
local function always(): boolean
	return true
end

return {
	["what was saved comes back"] = function()
		local world = setUp()
		local server = world.server()
		local status, data = server.load(KEY, 1, "a", fresh, always)
		assert(status == "Loaded" and data and data.cash == 50)
		data.cash = 1234
		data.backpack.Dirt = 7
		data.tools.Pickaxe = 3
		data.achievements.Digger1 = true
		data.unlocks.Table = true
		data.looks.Hat = "GoldHardHat"
		data.purchaseIds = { "one", "two" }
		data.bunkers[1].layout = "1|Stool|AAAAA"
		data.bunkers[1].tier = 2
		assert(server.save(KEY, 1, "a", data, true) == "Saved")

		local again, back = world.server().load(KEY, 1, "b", fresh, always)
		assert(again == "Loaded" and back)
		assert(back.cash == 1234 and back.backpack.Dirt == 7 and back.tools.Pickaxe == 3)
		assert(back.achievements.Digger1 and back.unlocks.Table and back.looks.Hat == "GoldHardHat")
		assert(#back.purchaseIds == 2 and back.purchaseIds[2] == "two")
		assert(back.bunkers[1].layout == "1|Stool|AAAAA" and back.bunkers[1].tier == 2)
		assert(back.bunkers[1].seed == 7, "the ore moved")
	end,

	["a second server waits for the first to finish, then sees its last save"] = function()
		local world = setUp()
		local first, second = world.server(), world.server()
		local _, data = first.load(KEY, 1, "a", fresh, always)
		assert(data)
		data.cash = 900
		world.during(function()
			assert(first.save(KEY, 1, "a", data, true) == "Saved")
		end)
		local status, loaded = second.load(KEY, 1, "b", fresh, always)
		assert(status == "Loaded" and loaded and loaded.cash == 900, status)
		assert(#world.waits == 1)
	end,

	["a save that stays locked is not loaded, until its server has been silent too long"] = function()
		local world = setUp()
		local first, second = world.server(), world.server()
		first.load(KEY, 1, "a", fresh, always)
		local status, data = second.load(KEY, 1, "b", fresh, always)
		assert(status == "Locked" and data == nil, status)
		world.pass(SaveConfig.lockSeconds)
		assert(second.load(KEY, 1, "c", fresh, always) == "Loaded")
	end,

	["autosaves keep the lock"] = function()
		local world = setUp()
		local first, second = world.server(), world.server()
		local _, data = first.load(KEY, 1, "a", fresh, always)
		assert(data)
		for _ = 1, 6 do
			world.pass(SaveConfig.autosaveSeconds)
			assert(first.save(KEY, 1, "a", data, false) == "Saved")
		end
		assert(second.load(KEY, 1, "b", fresh, always) == "Locked")
		-- Two autosaves may fail in a row without losing the save to someone else.
		assert(SaveConfig.lockSeconds > SaveConfig.autosaveSeconds * 3)
	end,

	["a server that lost its lock cannot overwrite the new one"] = function()
		local world = setUp()
		local first, second = world.server(), world.server()
		local _, old = first.load(KEY, 1, "a", fresh, always)
		world.pass(SaveConfig.lockSeconds)
		local _, new = second.load(KEY, 1, "b", fresh, always)
		assert(old and new)
		new.cash = 777
		assert(second.save(KEY, 1, "b", new, false) == "Saved")
		old.cash = 1
		assert(first.save(KEY, 1, "a", old, false) == "Lost")
		assert(first.save(KEY, 1, "a", old, true) == "Lost")
		assert(second.save(KEY, 1, "b", new, true) == "Saved")
		assert(first.save(KEY, 1, "a", old, true) == "Lost", "wrote to a save that was released")
		assert((world.memory.read(KEY) :: any).data.cash == 777)
	end,

	["short outages are retried, each time after a longer wait"] = function()
		local world = setUp()
		local server = world.server()
		world.memory.failNext(SaveConfig.attempts - 1)
		local status, data = server.load(KEY, 1, "a", fresh, always)
		assert(status == "Loaded" and data)
		assert(#world.waits == SaveConfig.attempts - 1 and world.waits[2] > world.waits[1])
		world.memory.failNext(SaveConfig.attempts - 1)
		data.cash = 60
		assert(server.save(KEY, 1, "a", data, true) == "Saved")
		assert((world.memory.read(KEY) :: any).data.cash == 60)
	end,

	["a long outage fails without changing the save"] = function()
		local world = setUp()
		local server = world.server()
		local _, data = server.load(KEY, 1, "a", fresh, always)
		assert(data)
		data.cash = 80
		server.save(KEY, 1, "a", data, true)
		world.memory.failNext(SaveConfig.attempts)
		local status, nothing, problem = server.load(KEY, 1, "b", fresh, always)
		assert(status == "Failed" and nothing == nil and problem)
		assert((world.memory.read(KEY) :: any).data.cash == 80)
	end,

	["a lost answer neither locks the player out nor looks like a lost save"] = function()
		local world = setUp()
		local server = world.server()
		world.memory.failNext(1, true)
		local status, data = server.load(KEY, 1, "a", fresh, always)
		assert(status == "Loaded" and data, status)
		data.cash = 90
		world.memory.failNext(1, true)
		assert(server.save(KEY, 1, "a", data, true) == "Saved")
		local again, back = server.load(KEY, 1, "b", fresh, always)
		assert(again == "Loaded" and back and back.cash == 90)
	end,

	["damaged and newer saves are left alone"] = function()
		for _, bad in { { version = 999, cash = 5 }, { version = 2, cash = 5 }, "x", {} } :: { any } do
			local world = setUp()
			world.memory.write(KEY, { data = bad })
			local status, data = world.server().load(KEY, 1, "a", fresh, always)
			assert(status == "Unreadable" and data == nil, status)
			local record = world.memory.read(KEY) :: any
			assert(record.lock == nil, "changed a save it could not read")
		end
	end,

	["leaving while the save loads stops the waiting"] = function()
		local world = setUp()
		world.server().load(KEY, 1, "a", fresh, always)
		local here = true
		world.during(function()
			here = false
		end)
		local status = world.server().load(KEY, 1, "b", fresh, function()
			return here
		end)
		assert(status == "Cancelled" and #world.waits == 1)
	end,

	["later changes do not reach a save that is already under way"] = function()
		local world = setUp()
		local server = world.server()
		local _, data = server.load(KEY, 1, "a", fresh, always)
		assert(data)
		world.memory.failNext(1)
		world.during(function()
			data.cash = 1
		end)
		assert(server.save(KEY, 1, "a", data, true) == "Saved")
		assert((world.memory.read(KEY) :: any).data.cash == 50)
	end,
}
