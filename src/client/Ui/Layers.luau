--!strict
-- Which of the interface's large screens are open. Small things on screen, such as the goal card, read
-- this to make room, so that no screen has to know the others.

export type Layer =
	"Title"
	| "Menu"
	| "Build"
	| "Results"
	| "Trade"
	| "Challenge"
	| "Request"
	| "Down"

local Layers = {}

local changed = Instance.new("BindableEvent")
Layers.Changed = changed.Event

local open: { [Layer]: boolean } = {}

function Layers.set(layer: Layer, isOpen: boolean)
	if (open[layer] == true) ~= isOpen then
		open[layer] = isOpen
		changed:Fire()
	end
end

function Layers.isOpen(layer: Layer): boolean
	return open[layer] == true
end

return Layers
