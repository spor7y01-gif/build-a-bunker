--!strict
-- Shows how a bunker is doing: small meters on screen while the player is in it, and the Systems tab of
-- the menu, where machines are switched and stores are filled. Every number comes from the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LifeSupportConfig = require(Shared.Config.LifeSupportConfig)
local MachineStatusCatalog = require(Shared.Config.MachineStatusCatalog)
local WorldConfig = require(Shared.Config.WorldConfig)
local BunkerLayout = require(Shared.Util.BunkerLayout)
local BunkerSystems = require(Shared.Util.BunkerSystems)
local MachineFacts = require(Shared.Util.MachineFacts)
local Progression = require(Shared.Util.Progression)
local BunkerReadings = require(script.Parent.Parent.BunkerReadings)
local MenuPanel = require(script.Parent.Parent.Ui.MenuPanel)
local Widgets = require(script.Parent.Parent.Ui.Widgets)
local NetworkController = require(script.Parent.NetworkController)

local REFRESH_SECONDS = 0.25
local METER_HEIGHT = 22
-- The readings that get a meter. The others are only in the menu, which keeps the screen clear.
local METERS = { "Power", "Battery", "Fuel", "Air", "Water", "Food", "Heat" }
-- These appear on screen only when something is wrong with them.
local ONLY_WHEN_LOW = { Water = true, Food = true, Heat = true }
local MOST_PROBLEMS = 3
local HELPINGS = LifeSupportConfig.mostHelpings

local palette = WorldConfig.palette
local localPlayer = Players.LocalPlayer

local SystemsController = { Name = "SystemsController" }

local pressed: (() -> ())? = nil

type Meter = { frame: Frame, name: TextLabel, value: TextLabel, fill: Frame }

local function newMeter(parent: Instance, name: string, order: number): Meter
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.LayoutOrder = order
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, 0, 0, METER_HEIGHT)
	frame.Visible = false
	frame.Parent = parent
	local label = Widgets.text(frame, 13)
	label.Text = name
	label.Size = UDim2.new(1, 0, 0, 16)
	local value = Widgets.text(frame, 13)
	value.Name = "Value"
	value.Size = UDim2.new(1, 0, 0, 16)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(0, 17)
	track.Size = UDim2.new(1, 0, 0, 4)
	track.BackgroundColor3 = Color3.fromHex(palette.darkMetal)
	Widgets.rounded(track, 2)
	track.Parent = frame
	local fill = Instance.new("Frame")
	Widgets.rounded(fill, 2)
	fill.Parent = track
	return { frame = frame, name = label, value = value, fill = fill }
end

local function buildMeters()
	local gui = Widgets.screen(localPlayer:WaitForChild("PlayerGui"), "Systems")
	local card = Instance.new("TextButton")
	card.Name = "Meters"
	card.Text = ""
	card.AutoButtonColor = false
	card.BackgroundColor3 = Color3.fromHex(palette.bedrock)
	card.BackgroundTransparency = 0.25
	-- The right edge is free between the player list and the jump button.
	card.AnchorPoint = Vector2.new(1, 0.5)
	card.Position = UDim2.new(1, -10, 0.48, 0)
	card.Size = UDim2.fromOffset(128, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Visible = false
	Widgets.rounded(card, 10)
	Widgets.padding(card, 10, 6)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 3)
	layout.Parent = card
	card.Parent = gui
	card.Activated:Connect(function()
		if pressed then
			pressed()
		end
	end)

	local faults = Widgets.text(card, 13)
	faults.Name = "Faults"
	faults.LayoutOrder = 0
	faults.Size = UDim2.new(1, 0, 0, 18)
	faults.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	faults.TextColor3 = Color3.fromHex(BunkerReadings.COLORS.Bad)
	local meters: { [string]: Meter } = {}
	for order, name in METERS do
		meters[name] = newMeter(card, name, order)
	end

	local function refresh()
		local plotId = BunkerReadings.plotHere()
		local contents = if plotId then BunkerReadings.contents(plotId) else nil
		if not contents or contents:GetAttribute("Sys_Air") == nil then
			card.Visible = false
			return
		end
		local count = BunkerReadings.number(contents, "Faults")
		faults.Visible = count > 0
		faults.Text = if count == 1 then "1 problem" else `{count} problems`

		local shown = count > 0
		local wanted: { [string]: BunkerReadings.Reading } = {}
		for _, reading in BunkerReadings.read(contents) do
			wanted[reading.name] = reading
		end
		-- Before the first machine there is nothing to watch, except air when it runs short.
		local hasMachines = wanted.Power ~= nil
		for name, meter in meters do
			local reading = wanted[name]
			local visible = reading ~= nil
				and (reading.level == "Bad" or hasMachines)
				and (reading.level ~= "Good" or not ONLY_WHEN_LOW[name])
			-- An empty larder is no reason to alarm someone who has just started.
			meter.frame.Visible = visible
			if visible then
				shown = true
				local color = Color3.fromHex(BunkerReadings.COLORS[reading.level])
				meter.value.Text = reading.value
				meter.value.TextColor3 = color
				meter.fill.BackgroundColor3 = color
				meter.fill.Size = UDim2.fromScale(reading.share, 1)
			end
		end
		card.Visible = shown
	end

	task.spawn(function()
		while true do
			refresh()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

type Machine = { model: Instance, id: number, status: MachineStatusCatalog.Status }

local LEVEL_ORDER: { [string]: number } = { Fault = 1, Warning = 2, Fine = 3 }

local function machinesOf(contents: Instance): { Machine }
	local found: { Machine } = {}
	local structures = contents:FindFirstChild("Structures")
	for _, model in if structures then structures:GetChildren() else {} do
		local status = MachineStatusCatalog.byId[model:GetAttribute("Status") :: any]
		local id = model:GetAttribute("PlacementId")
		if status and type(id) == "number" then
			table.insert(found, { model = model, id = id, status = status })
		end
	end
	return found
end

-- Fills the Systems tab, and returns what brings it up to date.
function SystemsController.buildTab(tab: MenuPanel.Tab): () -> ()
	-- The bunker the player is in if they may run it, and otherwise their own.
	local function plot(): number?
		local here = BunkerReadings.plotHere()
		return if here and BunkerReadings.mayControl(here) then here else BunkerReadings.ownPlot()
	end

	local heading = tab.heading("")
	-- What stopped comes first, so nobody has to scroll to learn what is wrong.
	local problems: { MenuPanel.Row } = {}
	for index = 1, MOST_PROBLEMS do
		problems[index] = tab.row(`Problem{index}`, nil, {})
	end
	local readings: { [string]: MenuPanel.Row } = {}
	for _, name in { "Power", "Battery", "Fuel", "Air", "Water", "Food", "Heat", "Structure" } do
		local buttons: { MenuPanel.ButtonSpec } = {}
		for _, supply in LifeSupportConfig.supplies do
			-- A supply that fills two stores gets its button at the first.
			local first = if supply.gives.fuel then "Fuel" else "Water"
			if name == first then
				table.insert(buttons, {
					name = supply.id,
					colorHex = palette.hazard,
					press = function()
						local plotId = plot()
						if plotId then
							local helpings = HELPINGS
							for material, count in supply.takes do
								local has = localPlayer:GetAttribute(
										`Material_{material}`
									) :: number? or 0
								helpings = math.min(helpings, has // count)
							end
							NetworkController.send(
								"AddSupply",
								supply.id,
								math.max(1, helpings),
								plotId
							)
						end
					end,
				})
			end
		end
		readings[name] = tab.row(name, nil, buttons)
	end

	local machinesHeading = tab.heading("Machines")
	local rows: { MenuPanel.Row } = {}
	local shown: { Machine } = {}
	-- Keeps each machine in its row while the tab is open, so a button never changes under a finger.
	local order: { [number]: number } = {}
	local orderedPlot: number? = nil
	local refreshedAt = 0

	local function sort(machines: { Machine }, plotId: number)
		local stale = plotId ~= orderedPlot or os.clock() - refreshedAt > 1
		local count = 0
		for _, machine in machines do
			stale = stale or order[machine.id] == nil
			count += 1
		end
		if stale then
			table.sort(machines, function(a: Machine, b: Machine): boolean
				local first, second = LEVEL_ORDER[a.status.level], LEVEL_ORDER[b.status.level]
				return if first ~= second then first < second else a.id < b.id
			end)
			table.clear(order)
			for position, machine in machines do
				order[machine.id] = position
			end
			orderedPlot = plotId
		else
			table.sort(machines, function(a: Machine, b: Machine): boolean
				return order[a.id] < order[b.id]
			end)
		end
		refreshedAt = os.clock()
	end

	local function addRow(index: number): MenuPanel.Row
		return tab.row(`Machine{index}`, nil, {
			{
				name = "Switch",
				colorHex = palette.leafLight,
				press = function()
					local machine = shown[index]
					if machine then
						NetworkController.send(
							"SwitchMachine",
							machine.model:GetAttribute("PlotId"),
							machine.id
						)
					end
				end,
			},
		})
	end

	return function()
		local plotId = plot()
		local contents = if plotId then BunkerReadings.contents(plotId) else nil
		if not plotId or not contents then
			heading.Text = "You have no bunker on this server"
			for _, row in problems do
				row.setVisible(false)
			end
			for _, row in readings do
				row.setVisible(false)
			end
			for _, row in rows do
				row.setVisible(false)
			end
			machinesHeading.Text = ""
			return
		end

		local faults = BunkerReadings.number(contents, "Faults")
		heading.Text = if faults == 0
			then "Everything is working"
			elseif faults == 1 then "1 machine needs you"
			else `{faults} machines need you`
		local seen: { [string]: boolean } = {}
		for _, reading in BunkerReadings.read(contents) do
			local row = readings[reading.name]
			seen[reading.name] = true
			row.setText(`{reading.name}: {reading.value}`, reading.detail)
			row.setProgress(reading.share, BunkerReadings.COLORS[reading.level])
		end
		for name, row in readings do
			row.setVisible(seen[name] == true)
		end
		for _, supply in LifeSupportConfig.supplies do
			local row = readings[if supply.gives.fuel then "Fuel" else "Water"]
			local canPay = true
			for material, count in supply.takes do
				local has = localPlayer:GetAttribute(`Material_{material}`) :: number? or 0
				canPay = canPay and has >= count
			end
			local what = Progression.costText({ cash = 0, materials = supply.takes })
			row.setButton(
				supply.id,
				if canPay then `Add {string.gsub(what, "^%d+ ", "")}` else `Needs {what}`,
				canPay
			)
		end

		shown = machinesOf(contents)
		sort(shown, plotId)
		machinesHeading.Text = if #shown == 0
			then "No machines yet. Upgrade your bunker to a Shelter to build the first"
			else "Machines"
		for index, machine in shown do
			local row = rows[index]
			if not row then
				row = addRow(index)
				rows[index] = row
			end
			local structure =
				BunkerLayout.structure(machine.model:GetAttribute("StructureId") :: string)
			local cell = machine.model:GetAttribute("Cell") :: Vector3
			local tier = machine.model:GetAttribute("Tier") :: number
			if structure then
				local status = machine.status
				row.setText(
					`{structure.displayName}: {status.label}`,
					`Layer {cell.Y + 1}. `
						.. (
							if status.level == "Fine" and status.runs
								then `{MachineFacts.summary(structure, tier)}.`
								else status.advice
						)
				)
				row.setSwatch(status.colorHex)
				row.setButton(
					"Switch",
					if BunkerSystems.canSwitch(structure)
						then (if status.id == "Off" then "Turn on" else "Turn off")
						else nil,
					true
				)
			end
			row.setVisible(true)
		end
		local stopped = 0
		for _, machine in shown do
			if machine.status.level ~= "Fault" or stopped == MOST_PROBLEMS then
				continue
			end
			stopped += 1
			local structure =
				BunkerLayout.structure(machine.model:GetAttribute("StructureId") :: string)
			local row = problems[stopped]
			row.setText(
				`{if structure then structure.displayName else "Machine"}: {machine.status.label}`,
				machine.status.advice
			)
			row.setSwatch(machine.status.colorHex)
			row.setVisible(true)
		end
		for index = stopped + 1, MOST_PROBLEMS do
			problems[index].setVisible(false)
		end
		for index = #shown + 1, #rows do
			rows[index].setVisible(false)
		end
	end
end

-- MenuController opens the Systems tab when the meters are pressed.
function SystemsController.onPressed(run: () -> ())
	pressed = run
end

function SystemsController.Start()
	buildMeters()
end

return SystemsController
