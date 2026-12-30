--!strict
-- Short messages near the top of the screen, newest last. Saying the same thing again keeps the one that
-- is there, and more than a few push the oldest out, so they never cover the game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiTheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UiTheme)
local Screen = require(script.Parent.Screen)
local Widgets = require(script.Parent.Widgets)

export type Kind = "Good" | "Bad"
export type Toasts = {
	say: (text: string, kind: Kind, seconds: number?) -> (),
	setTop: (offset: number) -> (),
}

local MOST = 3
local MAX_WIDTH = 520
-- Longer texts stay longer.
local SECONDS_PER_LETTER = 0.035

type Toast = { label: TextLabel, endsAt: number }

local Toasts = {}

function Toasts.new(playerGui: Instance): Toasts
	-- Above the menu, so that it does not cover the answer to a button pressed in it.
	local _, root = Screen.new(playerGui, "Notices", 10)
	local stack = Widgets.group(root, "Stack")
	stack.AnchorPoint = Vector2.new(0.5, 0)
	stack.Position = UDim2.new(0.5, 0, 0, 60)
	stack.Size = UDim2.new(1, -16, 0, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.column(stack, 5).HorizontalAlignment = Enum.HorizontalAlignment.Center

	local shown: { Toast } = {}
	local made = 0

	local function remove(toast: Toast)
		local index = table.find(shown, toast)
		if index then
			table.remove(shown, index)
			toast.label:Destroy()
		end
	end

	local function expire(toast: Toast)
		task.delay(math.max(0, toast.endsAt - os.clock()), function()
			if toast.endsAt > os.clock() + 0.01 then
				expire(toast) -- It was said again.
			else
				remove(toast)
			end
		end)
	end

	return {
		say = function(text: string, kind: Kind, seconds: number?)
			local lasts = seconds or UiTheme.seconds.message + #text * SECONDS_PER_LETTER
			for _, toast in shown do
				if toast.label.Text == text then
					toast.endsAt = os.clock() + lasts
					return
				end
			end
			if #shown >= MOST then
				remove(shown[1])
			end
			made += 1
			local label = Widgets.text(stack, UiTheme.text.body, "Bold")
			label.Name = `Message{made}`
			label.LayoutOrder = made
			label.Text = text
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.BackgroundColor3 = Color3.fromHex(
				if kind == "Bad" then UiTheme.color.badFill else UiTheme.color.raised
			)
			label.BackgroundTransparency = 0.06
			label.AutomaticSize = Enum.AutomaticSize.XY
			Widgets.maxSize(label, MAX_WIDTH)
			Widgets.rounded(label, UiTheme.corner.medium)
			Widgets.padding(label, 14, 8)
			local toast = { label = label, endsAt = os.clock() + lasts }
			table.insert(shown, toast)
			expire(toast)
		end,
		setTop = function(offset: number)
			stack.Position = UDim2.new(0.5, 0, 0, offset)
		end,
	}
end

return Toasts
