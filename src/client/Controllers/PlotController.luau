--!strict
-- Points the player back to their own plot, and shows who may build when they use a plot's sign.
-- The server sends plot state as attributes; this only displays it and asks for changes.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.WorldConfig)
local DeviceController = require(script.Parent.DeviceController)
local NetworkController = require(script.Parent.NetworkController)

local MARKER_MIN_DISTANCE = 90
local PANEL_SIZE = Vector2.new(400, 380)
local PANEL_SIZE_WITHOUT_LIST = Vector2.new(400, 130)
local ROW_HEIGHT = 52 -- Large enough to tap.

local palette = WorldConfig.palette
local localPlayer = Players.LocalPlayer

local PlotController = { Name = "PlotController" }

local states: Folder
local openPlot: Configuration? = nil

local panel: Frame
local titleLabel: TextLabel
local note: TextLabel
local list: ScrollingFrame
local limit: UISizeConstraint
local closeButton: TextButton

local function rounded(object: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = object
end

local function text(parent: Instance, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.GothamMedium)
	label.TextColor3 = Color3.fromHex(palette.cream)
	label.TextSize = size
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function button(parent: Instance, label: string, colorHex: string): TextButton
	local object = Instance.new("TextButton")
	object.BackgroundColor3 = Color3.fromHex(colorHex)
	object.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	object.TextColor3 = Color3.fromHex(palette.bedrock)
	object.TextSize = 16
	object.Text = label
	rounded(object, 10)
	object.Parent = parent
	return object
end

local function buildPanel(gui: ScreenGui)
	panel = Instance.new("Frame")
	panel.Name = "PlotPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.85)
	panel.BackgroundColor3 = Color3.fromHex(palette.bedrock)
	panel.Visible = false
	rounded(panel, 16)
	limit = Instance.new("UISizeConstraint")
	limit.Parent = panel
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 14)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.PaddingLeft = UDim.new(0, 16)
	padding.PaddingRight = UDim.new(0, 16)
	padding.Parent = panel

	titleLabel = text(panel, 22)
	titleLabel.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.TextWrapped = false
	titleLabel.Size = UDim2.new(1, -56, 0, 44)

	note = text(panel, 16)
	note.Position = UDim2.fromOffset(0, 48)
	note.Size = UDim2.new(1, 0, 0, 44)
	note.TextYAlignment = Enum.TextYAlignment.Top

	closeButton = button(panel, "X", palette.hazard)
	closeButton.Name = "Close"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.fromScale(1, 0)
	closeButton.Size = UDim2.fromOffset(44, 44)

	list = Instance.new("ScrollingFrame")
	list.Name = "Players"
	list.Position = UDim2.fromOffset(0, 98)
	list.Size = UDim2.new(1, 0, 1, -98)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.Name
	layout.Parent = list
	list.Parent = panel
	panel.Parent = gui
end

local function addRow(state: Configuration, player: Player)
	local allowed = state:GetAttribute(`Builder_{player.UserId}`) == true
	local row = Instance.new("Frame")
	row.Name = player.Name
	row.BackgroundColor3 = Color3.fromHex(palette.darkMetal)
	row.Size = UDim2.new(1, -8, 0, ROW_HEIGHT)
	rounded(row, 10)

	local name = text(row, 17)
	name.Position = UDim2.fromOffset(12, 0)
	name.Size = UDim2.new(1, -148, 1, 0)
	name.TextWrapped = false
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Text = player.DisplayName

	local toggle = button(
		row,
		if allowed then "Can build" else "Can visit",
		if allowed then palette.leafLight else palette.concrete
	)
	toggle.Name = "Toggle"
	toggle.AnchorPoint = Vector2.new(1, 0.5)
	toggle.Position = UDim2.new(1, -4, 0.5, 0)
	toggle.Size = UDim2.fromOffset(124, 44)
	toggle.Activated:Connect(function()
		NetworkController.send("SetBuilder", player.UserId, not allowed)
	end)
	row.Parent = list
end

local function render()
	local state = openPlot
	panel.Visible = state ~= nil
	if not state then
		return
	end

	-- Rebuilding the rows drops the gamepad selection, so it is put back on the same player.
	local selected = GuiService.SelectedObject
	local selectedRow = if selected and selected:IsDescendantOf(list)
		then (selected.Parent :: Instance).Name
		else nil
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local ownerId = state:GetAttribute("OwnerUserId")
	if ownerId == 0 then
		titleLabel.Text = "Vacant plot"
		note.Text = "Nobody lives here yet."
	elseif ownerId ~= localPlayer.UserId then
		titleLabel.Text = `{state:GetAttribute("OwnerName")}'s Bunker`
		note.Text = if state:GetAttribute(`Builder_{localPlayer.UserId}`) == true
			then "You can look around and build here."
			else "You can look around. Only the owner can let you build."
	else
		titleLabel.Text = "Your bunker"
		local others = 0
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer then
				others += 1
				addRow(state, player)
			end
		end
		note.Text = if others > 0
			then "Anyone can visit. Tap a player to change whether they can build."
			else "Anyone can visit. When others join, you can let them build here."
	end

	limit.MaxSize = if list:FindFirstChildOfClass("Frame")
		then PANEL_SIZE
		else PANEL_SIZE_WITHOUT_LIST

	if selectedRow then
		local row = list:FindFirstChild(selectedRow)
		GuiService.SelectedObject = if row
			then row:FindFirstChild("Toggle") :: GuiObject
			else closeButton
	end
end

local function close()
	openPlot = nil
	GuiService.SelectedObject = nil
	render()
end

local function runMarker(gui: ScreenGui)
	-- Terrain is never streamed out, unlike the sign itself.
	local anchor = Instance.new("Attachment")
	anchor.Name = "HomeMarker"
	anchor.Parent = Workspace.Terrain

	local marker = Instance.new("BillboardGui")
	marker.Name = "HomeMarker"
	marker.Adornee = anchor
	marker.AlwaysOnTop = true
	marker.Size = UDim2.fromOffset(120, 34)
	marker.Enabled = false
	local label = text(marker, 16)
	label.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 0.25
	label.BackgroundColor3 = Color3.fromHex(palette.bedrock)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = "Your bunker"
	rounded(label, 10)
	marker.Parent = gui

	while true do
		local home: Vector3? = nil
		for _, state in states:GetChildren() do
			if state:GetAttribute("OwnerUserId") == localPlayer.UserId then
				home = state:GetAttribute("SignPosition") :: Vector3
			end
		end
		local character = localPlayer.Character
		if home and character then
			anchor.WorldPosition = home
			marker.Enabled = (character:GetPivot().Position - home).Magnitude > MARKER_MIN_DISTANCE
		else
			marker.Enabled = false
		end
		task.wait(0.5)
	end
end

function PlotController.Start()
	states = ReplicatedStorage:WaitForChild("PlotStates") :: Folder

	local gui = Instance.new("ScreenGui")
	gui.Name = "Plot"
	gui.ResetOnSpawn = false
	buildPanel(gui)
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	closeButton.Activated:Connect(close)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local plotId = prompt:GetAttribute("PlotId")
		local state = plotId and states:FindFirstChild(tostring(plotId))
		if not state then
			return
		end
		openPlot = state :: Configuration
		render()
		if DeviceController.current() == "Gamepad" then
			GuiService.SelectedObject = closeButton
		end
	end)

	-- Walking away from the sign closes the panel.
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		local plotId = prompt:GetAttribute("PlotId")
		if openPlot and openPlot.Name == tostring(plotId) then
			close()
		end
	end)

	for _, state in states:GetChildren() do
		state.AttributeChanged:Connect(function()
			if openPlot == state then
				render()
			end
		end)
	end
	Players.PlayerAdded:Connect(render)
	Players.PlayerRemoving:Connect(function()
		-- The leaving player is still listed while this event runs.
		task.defer(render)
	end)

	task.spawn(runMarker, gui)
end

return PlotController
