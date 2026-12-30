--!strict
-- Runs every spec outside Roblox with `lune run tests/run`. A spec returns { [name]: test }.
local fs = require("@lune/fs")
local process = require("@lune/process")

local passed, failed = 0, 0
local files = fs.readDir("tests/specs")
table.sort(files)

for _, file in files do
	local spec = (require)(`./specs/{string.gsub(file, "%.luau$", "")}`) :: { [string]: () -> () }
	local names = {}
	for name in spec do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local ok, message = pcall(spec[name])
		if ok then
			passed += 1
		else
			failed += 1
			print(`FAIL {file}: {name}\n  {message}`)
		end
	end
end

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 and passed > 0 then 0 else 1)
