--!strict
-- Puts players in order for a leaderboard.

export type Entry = { userId: number, name: string, score: number }
export type Ranked = { userId: number, name: string, score: number, rank: number }

local Ranking = {}

-- Highest first. Equal scores share a rank, and the next one down skips the shared places.
function Ranking.sort(entries: { Entry }): { Ranked }
	local sorted = table.clone(entries)
	table.sort(sorted, function(a: Entry, b: Entry): boolean
		if a.score ~= b.score then
			return a.score > b.score
		elseif a.name ~= b.name then
			return a.name < b.name
		end
		return a.userId < b.userId
	end)
	local ranked: { Ranked } = {}
	for index, entry in sorted do
		local above = ranked[index - 1]
		table.insert(ranked, {
			userId = entry.userId,
			name = entry.name,
			score = entry.score,
			rank = if above and above.score == entry.score then above.rank else index,
		})
	end
	return ranked
end

return Ranking
