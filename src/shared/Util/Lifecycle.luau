--!strict
-- Starts services and controllers in two passes. Every module's Init runs before any module's
-- Start, so a Start may rely on every other module being ready. Init must not yield.

-- Init and Start are optional functions. They are left out of this type because Luau does not accept
-- a module that lacks a field, even when the field is declared optional.
export type Module = {
	read Name: string,
}

local Lifecycle = {}

function Lifecycle.run(modules: { Module })
	local seen: { [string]: boolean } = {}
	for _, module in modules do
		if seen[module.Name] then
			error(`Two lifecycle modules are both named "{module.Name}"`)
		end
		seen[module.Name] = true
	end

	for _, module in modules do
		local init = (module :: any).Init :: (() -> ())?
		if init then
			init()
		end
	end

	for _, module in modules do
		local start = (module :: any).Start :: (() -> ())?
		if start then
			start()
		end
	end
end

return Lifecycle
