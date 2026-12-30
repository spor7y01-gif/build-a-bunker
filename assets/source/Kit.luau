--!strict
-- Shapes that model recipes are written in. Positions are in studs from the model's origin, which is
-- the center of the base of its first cell block. The front of a model faces -Z, as in Roblox.

export type Vec = { number } -- { x, y, z }

export type Part = {
	shape: "Block" | "Cylinder" | "Ball" | "Wedge" | "Truss",
	slot: string,
	size: Vec,
	position: Vec,
	rotation: Vec, -- Degrees, applied like CFrame.Angles.
	name: string,
	group: string?, -- A moving group. Its first part sits on the pivot.
	collide: boolean,
	hidden: boolean, -- Collision only.
	light: { range: number, brightness: number }?,
}

export type Options = {
	name: string?,
	rotation: Vec?,
	group: string?,
	collide: boolean?,
	hidden: boolean?,
	light: { range: number, brightness: number }?,
}

-- Spin turns without stopping. Swing moves between 0 and `amount` degrees around the pivot.
export type Motion = {
	kind: "Spin" | "Swing",
	axis: Vec,
	amount: number, -- Degrees per second for Spin, degrees for Swing.
}

export type Recipe = {
	id: string,
	category: string,
	description: string,
	systems: string, -- Gameplay that uses it.
	kind: "Structure" | "Tool" | "Prop",
	sizeCells: { x: number, y: number, z: number }?, -- Required for a Structure.
	variants: { string }?, -- The first is the look saved in the model file.
	motions: { [string]: Motion }?,
	parts: { Part },
}

local Kit = {}

local function make(shape: any, slot: string, size: Vec, position: Vec, options: Options?): Part
	local extra: Options = options or {}
	return {
		shape = shape,
		slot = slot,
		size = size,
		position = position,
		rotation = extra.rotation or { 0, 0, 0 },
		name = extra.name or slot,
		group = extra.group,
		collide = extra.collide == true or extra.hidden == true,
		hidden = extra.hidden == true,
		light = extra.light,
	}
end

function Kit.block(slot: string, size: Vec, position: Vec, options: Options?): Part
	return make("Block", slot, size, position, options)
end

-- The tall side faces +Z and the slope runs down toward -Z.
function Kit.wedge(slot: string, size: Vec, position: Vec, options: Options?): Part
	return make("Wedge", slot, size, position, options)
end

function Kit.ball(slot: string, diameter: number, position: Vec, options: Options?): Part
	return make("Ball", slot, { diameter, diameter, diameter }, position, options)
end

-- Roblox cylinders lie along X, so the axis is turned here rather than in every recipe.
function Kit.cylinder(
	slot: string,
	diameter: number,
	length: number,
	axis: "x" | "y" | "z",
	position: Vec,
	options: Options?
): Part
	local part = make("Cylinder", slot, { length, diameter, diameter }, position, options)
	if axis == "y" then
		part.rotation = { 0, 0, 90 }
	elseif axis == "z" then
		part.rotation = { 0, 90, 0 }
	end
	return part
end

-- An invisible ladder. Roblox characters climb trusses without any script.
function Kit.truss(size: Vec, position: Vec): Part
	return make("Truss", "Frame", size, position, { name = "Climb", hidden = true })
end

return Kit
