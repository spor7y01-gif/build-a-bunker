--!strict
-- The shape of a player's saved data, and the steps that bring older saves up to date.

export type PlacedStructure = {
	id: string,
	cell: number, -- Index from Grid.toIndex for the structure's lowest corner.
	rotation: number, -- Quarter turns, 0 to 3.
}

export type Bunker = {
	seed: number, -- Decides where ore is. Never send it to a client.
	excavated: string, -- Serialized CellSet.
	structures: { PlacedStructure },
}

export type PlayerData = {
	version: number,
	cash: number,
	ownedTools: { string },
	equippedTool: string,
	backpack: { [string]: number },
	bunkers: { Bunker },
	-- Receipts already granted, newest last, so a repeated receipt is never granted twice.
	purchaseIds: { string },
}

type Migration = (data: any) -> ()

-- migrations[n] turns version n into version n + 1, in place. Never edit one that has shipped.
local migrations: { Migration } = {}

local PlayerSchema = {}

PlayerSchema.CURRENT_VERSION = #migrations + 1

function PlayerSchema.newPlayer(
	startingCash: number,
	startingToolId: string,
	seed: number
): PlayerData
	return {
		version = PlayerSchema.CURRENT_VERSION,
		cash = startingCash,
		ownedTools = { startingToolId },
		equippedTool = startingToolId,
		backpack = {},
		bunkers = { { seed = seed, excavated = "", structures = {} } },
		purchaseIds = {},
	}
end

-- Upgrades `data` in place. On failure the caller must not save, or it would overwrite data that
-- this server does not understand, such as a save from a newer server during a rolling update.
-- `steps` exists so tests can exercise the logic before the first real migration.
function PlayerSchema.migrate(data: any, steps: { Migration }?): (boolean, string?)
	local pending = steps or migrations
	local target = #pending + 1

	if type(data) ~= "table" or type(data.version) ~= "number" then
		return false, "saved data has no version"
	end
	if data.version % 1 ~= 0 or data.version < 1 then
		return false, `saved data has an invalid version ({data.version})`
	end
	if data.version > target then
		return false, `saved data is version {data.version}, but this server supports {target}`
	end

	while data.version < target do
		local from = data.version
		pending[from](data)
		data.version = from + 1
	end
	return true, nil
end

return PlayerSchema
