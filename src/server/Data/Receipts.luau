--!strict
-- Decides what happens to a developer product receipt. Roblox repeats a receipt until it is confirmed, on
-- any server, so the rules are:
--
-- 1. The reward and the receipt's id go into the player's data in one step that never yields. They are
--    therefore always saved together, or not at all.
-- 2. The receipt is confirmed only after a save that holds both has succeeded.
-- 3. A receipt whose id is already there is saved and confirmed, and gives nothing.
--
-- If the player leaves or the server stops in between, their last save holds both and the next server
-- confirms. If that save fails too, neither was kept, and the next server gives the reward.

export type Ledger = { purchaseIds: { string } }
export type Steps<T> = {
	-- The data of the player who paid, if it is loaded and can be saved. May yield.
	visit: () -> (T & Ledger)?,
	-- Puts the reward into the data. Must not yield. Returns false when this server cannot give it.
	give: (data: T & Ledger) -> boolean,
	-- Saves the data. May yield. Returns whether it is stored for certain.
	save: () -> boolean,
}
export type Outcome = "Confirmed" | "Repeated" | "NotYet"

local Receipts = {}

-- Only "NotYet" may tell Roblox to send the receipt again.
function Receipts.settle<T>(purchaseId: string, kept: number, steps: Steps<T>): Outcome
	local data = steps.visit()
	if not data then
		return "NotYet"
	end
	local known = table.find(data.purchaseIds, purchaseId) ~= nil
	if not known then
		if not steps.give(data) then
			return "NotYet"
		end
		table.insert(data.purchaseIds, purchaseId)
		while #data.purchaseIds > kept do
			table.remove(data.purchaseIds, 1)
		end
	end
	if not steps.save() then
		return "NotYet"
	end
	return if known then "Repeated" else "Confirmed"
end

return Receipts
