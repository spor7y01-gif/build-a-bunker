--!strict
-- Looks a player can wear or carry. Of each kind they show one at a time, or none. MonetizationConfig says
-- which pass gives each. Saves store the id, so it is permanent.

export type Kind = "NameTag" | "Hat" | "ToolSkin" | "Companion"
export type Look = {
	id: string,
	kind: Kind,
	displayName: string,
	description: string,
	-- Its model, and what a preview shows. A name tag has none.
	model: string?,
	variant: string?, -- In AssetStyles. For a tool skin, what it puts over every tool.
	text: string?, -- On a name tag.
	colorHex: string?,
}

local looks: { Look } = {
	{
		id = "FounderTag",
		kind = "NameTag",
		displayName = "Founder tag",
		description = "Shows that you were here early.",
		text = "FOUNDER",
		colorHex = "#E6A15A",
	},
	{
		id = "VipTag",
		kind = "NameTag",
		displayName = "VIP tag",
		description = "Three letters over your head.",
		text = "VIP",
		colorHex = "#FFD98A",
	},
	{
		id = "GoldHardHat",
		kind = "Hat",
		displayName = "Gold hard hat",
		description = "Safety first, and it shines.",
		model = "HardHat",
	},
	{
		id = "GoldenTools",
		kind = "ToolSkin",
		displayName = "Golden tools",
		description = "Every tool you own, in gold. They dig as before.",
		model = "Pickaxe",
		variant = "GoldenTool",
	},
	{
		id = "Robot",
		kind = "Companion",
		displayName = "Robot Assistant",
		description = "Follows you and fetches loose rock and ore from twice as far away.",
		model = "HelperRobot",
	},
}

return looks
