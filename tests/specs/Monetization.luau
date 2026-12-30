--!strict
-- What is for sale, what it adds up to, and that a receipt gives its reward exactly once.
local BunkerLayout = require("../../src/shared/Util/BunkerLayout")
local Blueprint = require("../../src/shared/Util/Blueprint")
local CosmeticCatalog = require("../../src/shared/Config/CosmeticCatalog")
local Entitlements = require("../../src/shared/Util/Entitlements")
local LookCatalog = require("../../src/shared/Config/LookCatalog")
local MaterialCatalog = require("../../src/shared/Config/MaterialCatalog")
local MonetizationConfig = require("../../src/shared/Config/MonetizationConfig")
local PlayerSchema = require("../../src/server/Data/PlayerSchema")
local Receipts = require("../../src/server/Data/Receipts")
local StoreRules = require("../../src/shared/Util/StoreRules")
local StructureCatalog = require("../../src/shared/Config/StructureCatalog")

type Fake = { cash: number, purchaseIds: { string } }

-- A player whose saves can be made to fail. `stored` is what the data store would hold.
local function shop(purchaseIds: { string }?)
	local fake = {
		data = { cash = 0, purchaseIds = purchaseIds or {} } :: Fake?,
		stored = { cash = 0, purchaseIds = {} } :: Fake,
		saves = true,
		gives = true,
	}
	function fake.receive(id: string, kept: number?): Receipts.Outcome
		return Receipts.settle(id, kept or 200, {
			visit = function(): Fake?
				return fake.data
			end,
			give = function(data: Fake): boolean
				if fake.gives then
					data.cash += 100
				end
				return fake.gives
			end,
			save = function(): boolean
				local data = fake.data
				if fake.saves and data then
					fake.stored = { cash = data.cash, purchaseIds = table.clone(data.purchaseIds) }
				end
				return fake.saves
			end,
		})
	end
	return fake
end

local function offer(key: string): MonetizationConfig.Offer
	return assert(Entitlements.offer(key), key)
end

local function situation(changes: { [string]: any }?): StoreRules.Situation
	local now: any =
		{ phase = "Calm", saveState = nil, owned = false, boostSeconds = 0, extraQuests = 0 }
	for key, value in changes or {} do
		now[key] = value
	end
	return now
end

return {
	["every offer is explained and gives something that exists"] = function()
		local looks, collections, materials = {}, {}, {}
		for _, look in LookCatalog do
			looks[look.id] = true
		end
		for _, collection in CosmeticCatalog do
			collections[collection.id] = true
		end
		for _, material in MaterialCatalog do
			materials[material.id] = true
		end
		for _, entry in MonetizationConfig.offers do
			local key = entry.key
			assert(#entry.displayName > 0 and #entry.description > 0 and #entry.fine > 0, key)
			assert(#entry.benefits > 0 and #entry.pictures > 0, key)
			assert(entry.robloxId >= 0 and entry.robloxId % 1 == 0, key)
			if entry.kind == "GamePass" then
				local grants = assert(entry.grants, key)
				assert(next(grants :: any) ~= nil and entry.reward == nil, key)
				for _, id in grants.looks or {} do
					assert(looks[id], id)
				end
				for _, id in grants.collections or {} do
					assert(collections[id], id)
				end
			else
				local reward = assert(entry.reward, key)
				assert(entry.grants == nil and reward.amount >= 0, key)
				if reward.kind == "Materials" then
					assert(reward.materials and next(reward.materials) ~= nil, key)
				end
				for id, count in reward.materials or {} do
					assert(materials[id] and count > 0, id)
				end
			end
		end
	end,

	["two offers never share a Roblox id"] = function()
		local seen: { [string]: string } = {}
		for _, entry in MonetizationConfig.offers do
			if entry.robloxId > 0 then
				local id = `{entry.kind} {entry.robloxId}`
				assert(not seen[id], `{entry.key} and {seen[id]} share {id}`)
				seen[id] = entry.key
			end
		end
	end,

	["every collection and look comes with exactly one pass"] = function()
		local count: { [string]: number } = {}
		for _, entry in MonetizationConfig.offers do
			local grants = entry.grants or {} :: any
			for _, list in { grants.collections or {}, grants.looks or {} } do
				for _, id in list do
					count[id] = (count[id] or 0) + 1
				end
			end
		end
		for _, look in LookCatalog do
			assert(count[look.id] == 1, look.id)
		end
		for _, collection in CosmeticCatalog do
			assert(count[collection.id] == 1, collection.id)
		end
	end,

	["collection pieces work and cost like the ordinary ones"] = function()
		local found = 0
		for _, collection in CosmeticCatalog do
			for _, piece in collection.pieces do
				local made = assert(BunkerLayout.structure(piece.id), piece.id)
				local base = assert(BunkerLayout.structure(piece.base), piece.base)
				assert(made.collection == collection.id and base.collection == nil, piece.id)
				assert(made.price >= base.price, `{piece.id} is cheaper than {piece.base}`)
				assert(made.durability == base.durability, piece.id)
				assert(made.slot == base.slot and made.category == base.category, piece.id)
				found += 1
			end
		end
		local marked = 0
		for _, structure in StructureCatalog do
			marked += if structure.collection then 1 else 0
		end
		assert(found == marked and found == 42, `{found} pieces, {marked} marked`)
	end,

	["passes add up"] = function()
		local none = Entitlements.sum({})
		assert(none.bunkerSlots == 1 and none.blueprints == 0 and not none.paints)
		assert(next(none.collections) == nil and next(none.looks) == nil)
		local some = Entitlements.sum({ BunkerSlot = true, BunkerArchitect = true, Vip = true })
		assert(some.bunkerSlots == 2 and some.blueprints == 3)
		assert(some.collections.Futuristic and some.collections.RetroAtomic)
		assert(some.looks.VipTag and not some.looks.Robot)
		-- A product's key, or one that does not exist, gives nothing.
		assert(Entitlements.sum({ CashSmall = true, Nope = true }).bunkerSlots == 1)
	end,

	["nothing without an id is available"] = function()
		local entry = table.clone(offer("Vip"))
		entry.robloxId = 0
		assert(not StoreRules.isAvailable(entry))
		entry.robloxId = 5
		assert(StoreRules.isAvailable(entry))
		entry.comingSoon = "Later"
		assert(not StoreRules.isAvailable(entry))
	end,

	["nothing is sold during a disaster, twice, or without saving"] = function()
		local pass, cash, boost = offer("Vip"), offer("CashSmall"), offer("DigBoost")
		for _, entry in { pass, cash, boost } do
			assert(StoreRules.problem(entry, situation()) == nil, entry.key)
			for _, phase in { "Preparation", "Active" } do
				assert(StoreRules.problem(entry, situation({ phase = phase })), entry.key)
			end
		end
		assert(StoreRules.problem(pass, situation({ owned = true })))
		assert(StoreRules.problem(cash, situation({ saveState = "Unsaved" })))
		local most = MonetizationConfig.mostBoostSeconds
		assert(StoreRules.problem(boost, situation({ boostSeconds = most })))
		assert(StoreRules.problem(cash, situation({ boostSeconds = most })) == nil)
		local quests = offer("ExtraQuests")
		assert(StoreRules.problem(quests, situation({ extraQuests = 2 })) == nil)
		assert(StoreRules.problem(quests, situation({ extraQuests = 3 })))
	end,

	["a player shows a look they own, or none"] = function()
		local owned = { VipTag = true }
		assert(StoreRules.activeLook("NameTag", owned, nil) == "VipTag")
		assert(StoreRules.activeLook("NameTag", owned, "FounderTag") == "VipTag")
		assert(StoreRules.activeLook("NameTag", owned, StoreRules.OFF) == nil)
		assert(StoreRules.activeLook("NameTag", {}, "VipTag") == nil)
		owned.FounderTag = true
		assert(StoreRules.activeLook("NameTag", owned, "VipTag") == "VipTag")
	end,

	["a resource boost always counts the same piece twice"] = function()
		local count, bonuses = 0, 0
		for piece = 1, MonetizationConfig.bonusPieceEvery * 5 do
			local bonus
			count, bonus = StoreRules.countPiece(count)
			assert(bonus == (piece % MonetizationConfig.bonusPieceEvery == 0), piece)
			bonuses += if bonus then 1 else 0
		end
		assert(bonuses == 5)
	end,

	["a receipt gives its reward once, however often it comes"] = function()
		local fake = shop()
		assert(fake.receive("a") == "Confirmed")
		assert(fake.receive("a") == "Repeated" and fake.receive("a") == "Repeated")
		assert(fake.receive("b") == "Confirmed")
		assert((fake.data :: Fake).cash == 200 and fake.stored.cash == 200)
	end,

	["a failed save is not confirmed, and the retry gives nothing more"] = function()
		local fake = shop()
		fake.saves = false
		assert(fake.receive("a") == "NotYet" and fake.receive("a") == "NotYet")
		assert((fake.data :: Fake).cash == 100 and fake.stored.cash == 0)
		fake.saves = true
		assert(fake.receive("a") == "Repeated")
		assert(fake.stored.cash == 100 and fake.stored.purchaseIds[1] == "a")
	end,

	["after a crash without a save, the next server gives the reward"] = function()
		local first = shop()
		first.saves = false
		assert(first.receive("a") == "NotYet")
		local second = shop()
		second.data = first.stored
		assert(second.receive("a") == "Confirmed" and second.stored.cash == 100)
	end,

	["a leaving save that worked is recognized by the next server"] = function()
		local first = shop()
		first.saves = false
		assert(first.receive("a") == "NotYet")
		local second = shop()
		second.data = first.data -- What the save on leaving stored.
		assert(second.receive("a") == "Repeated" and second.stored.cash == 100)
	end,

	["without data or a reward nothing is remembered"] = function()
		local fake = shop()
		fake.gives = false
		assert(fake.receive("a") == "NotYet" and #(fake.data :: Fake).purchaseIds == 0)
		fake.gives = true
		local data = fake.data
		fake.data = nil
		assert(fake.receive("a") == "NotYet")
		fake.data = data
		assert(fake.receive("a") == "Confirmed")
	end,

	["only the oldest receipts are forgotten"] = function()
		local fake = shop()
		for i = 1, 5 do
			assert(fake.receive(`r{i}`, 3) == "Confirmed")
		end
		local ids = (fake.data :: Fake).purchaseIds
		assert(#ids == 3 and ids[1] == "r3" and ids[3] == "r5")
	end,

	["version 6 gets everything Phase 7 needs and keeps the rest"] = function()
		local old: any = PlayerSchema.newPlayer(70, "RustyShovel", 5)
		old.version = 6
		for _, field in { "activeBunker", "boosts", "repairKits", "looks", "blueprints" } do
			old[field] = nil
		end
		old.cosmetics = {}
		old.purchaseIds = { "x" }
		assert(PlayerSchema.migrate(old))
		assert(old.activeBunker == 1 and old.repairKits == 0 and old.cosmetics == nil)
		assert(old.cash == 70 and old.purchaseIds[1] == "x" and old.bunkers[1].seed == 5)
		for field in PlayerSchema.newPlayer(0, "RustyShovel", 1) :: any do
			assert(old[field] ~= nil, `missing {field}`)
		end
	end,

	["the best bunker decides what a player can carry"] = function()
		local data = PlayerSchema.newPlayer(0, "RustyShovel", 1)
		data.bunkers[1].tier = 3
		table.insert(data.bunkers, PlayerSchema.newBunker(2))
		data.activeBunker = 2
		assert(PlayerSchema.bestTier(data) == 3 and PlayerSchema.activeBunker(data).tier == 1)
	end,

	["a blueprint holds the room and nothing outside it"] = function()
		local function piece(id: number, structureId: string, x: number, y: number, z: number): any
			return {
				id = id,
				structureId = structureId,
				x = x,
				y = y,
				z = z,
				rotation = 1,
				tier = 3,
				paint = 2,
			}
		end
		local text, count = Blueprint.capture({
			piece(1, "Stool", 10, 4, 10),
			piece(2, "Stool", 8, 4, 12),
			piece(3, "Stool", 7, 4, 10), -- Outside.
			piece(4, "Stool", 10, 5, 10), -- Another layer.
		}, 10, 4, 10)
		assert(text and count == 2 and Blueprint.count(text) == 2, `{count}`)
		local again = assert(Blueprint.at(text, 5, 2, 6))
		local places = {}
		for _, entry in again do
			places[`{entry.x} {entry.y} {entry.z}`] = entry.rotation == 1 and entry.paint == 2
		end
		assert(places["5 2 6"] and places["3 2 8"])
		assert(#assert(Blueprint.at(text, 1, 2, 6)) == 1, "a piece left the plot")
		assert(Blueprint.capture({}, 10, 4, 10) == nil and Blueprint.at("junk", 1, 1, 1) == nil)
	end,
}
