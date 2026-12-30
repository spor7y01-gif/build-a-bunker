--!strict
-- Reads what PolicyService answers. Free of Roblox, so that it can be tested. Anything that is not a clear yes
-- counts as no.

local Policy = {}

function Policy.allowsTrading(info: any): boolean
	return type(info) == "table" and info.IsPaidItemTradingAllowed == true
end

return Policy
