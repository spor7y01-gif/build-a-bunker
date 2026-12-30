--!strict
-- Stands in for the real data store in tests, and in Studio while the game is unpublished. Everything
-- is kept as text, as the real one does, so data that cannot be stored fails here too. It is lost when
-- the server stops.

local ProfileStore = require("./ProfileStore")

type Record = ProfileStore.Record

export type MemoryStore = {
	backend: ProfileStore.Backend,
	read: (key: string) -> Record?,
	write: (key: string, record: Record?) -> (),
	-- The next `count` calls error. With `afterWriting`, they change the store first, as happens when
	-- only the answer is lost. Calls for the keys in `except` neither fail nor count.
	failNext: (count: number, afterWriting: boolean?, except: { string }?) -> (),
	calls: () -> number,
}

local MemoryStore = {}

function MemoryStore.new(encode: (value: any) -> string, decode: (text: string) -> any): MemoryStore
	local texts: { [string]: string } = {}
	local failures = 0
	local failAfterWriting = false
	local spared: { string } = {}
	local calls = 0

	local function read(key: string): Record?
		local text = texts[key]
		return if text then decode(text) else nil
	end
	local function write(key: string, record: Record?)
		texts[key] = if record then encode(record) else nil :: any
	end

	return {
		backend = {
			update = function(key: string, transform: (old: Record?) -> Record?, _userId: number)
				calls += 1
				local failing = failures > 0 and not table.find(spared, key)
				if failing then
					failures -= 1
				end
				if failing and not failAfterWriting then
					error("the store is not answering (simulated)")
				end
				local new = transform(read(key))
				if new then
					write(key, new)
				end
				if failing then
					error("the answer was lost (simulated)")
				end
			end,
		},
		read = read,
		write = write,
		failNext = function(count: number, afterWriting: boolean?, except: { string }?)
			failures = count
			failAfterWriting = afterWriting == true
			spared = except or {}
		end,
		calls = function(): number
			return calls
		end,
	}
end

return MemoryStore
