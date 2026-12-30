--!strict
-- Disasters from the player's side: the warning, siren, sky, effects and results. The server decides
-- everything that matters and publishes it as attributes, which are listed in DisasterState and
-- DisasterService. Nothing here checks which disaster it is.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DisasterCatalog = require(Shared.Config.DisasterCatalog)
local DisasterRules = require(Shared.Util.DisasterRules)
local Audio = require(script.Parent.Parent.Effects.Audio)
local Shake = require(script.Parent.Parent.Effects.Shake)
local Sky = require(script.Parent.Parent.Effects.Sky)
local Strikes = require(script.Parent.Parent.Effects.Strikes)
local Water = require(script.Parent.Parent.Effects.Water)
local DisasterPanel = require(script.Parent.Parent.Ui.DisasterPanel)
local Layers = require(script.Parent.Parent.Ui.Layers)
local DeviceController = require(script.Parent.DeviceController)
local HudController = require(script.Parent.HudController)
local MenuController = require(script.Parent.MenuController)
local NetworkController = require(script.Parent.NetworkController)

type Disaster = DisasterCatalog.Disaster

local REFRESH_SECONDS = 0.2
local ANNOUNCE_SECONDS = 4
local RESULT_SECONDS = 20
local MOST_NAMES = 5
-- The siren sounds when a warning starts and just before the disaster does.
local SIREN_SECONDS = 9
local SIREN_LAST_SECONDS = 5
local BEEP_SECONDS = 0.45
local PHASE_WORDS: { [string]: string } =
	{ Preparation = "in", Active = "ends in", Recovery = "over" }

local localPlayer = Players.LocalPlayer

local DisasterController = { Name = "DisasterController" }

local state: Instance
local panel: DisasterPanel.DisasterPanel
local resultCount = 0

local function secondsLeft(): number?
	local endsAt = state:GetAttribute("EndsAt")
	return if type(endsAt) == "number"
		then math.max(0, endsAt - Workspace:GetServerTimeNow())
		else nil
end

local function clock(seconds: number): string
	local whole = math.ceil(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function currentDisaster(): Disaster?
	return DisasterRules.get(state:GetAttribute("DisasterId"))
end

-- What the player should know about where they stand.
local function statusOf(phase: string): (string?, DisasterPanel.Mood)
	local status = localPlayer:GetAttribute("DisasterStatus")
	if status == "Out" then
		return "Knocked out. Nothing can hurt you until it is over.", "Bad"
	end
	if status == "Down" then
		return "You are down. Somebody can help you up.", "Bad"
	end
	local warmth = localPlayer:GetAttribute("Warmth")
	if warmth == 0 then
		return "You are freezing!", "Bad"
	end
	if status == "Protected" then
		return "You are new here, so this one cannot hurt you or your bunker.", "Good"
	end
	local shelter = localPlayer:GetAttribute("Shelter")
	if shelter == "Sealed" then
		return "You are underground, behind closed doors.", "Good"
	elseif shelter == "Exposed" then
		return "You are underground, but the way in is open.", "Warn"
	elseif shelter == "Surface" then
		return "You are on the surface!", if phase == "Active" then "Bad" else "Warn"
	end
	return nil, "Warn"
end

-- The build catalog on a phone, the menu and the results need the place of the warning.
local function isCovered(): boolean
	return Layers.isOpen("Title")
		or Layers.isOpen("Menu")
		or Layers.isOpen("Results")
		or (Layers.isOpen("Build") and DeviceController.current() == "Touch")
end

local function refresh()
	local phase = state:GetAttribute("Phase") :: string? or "Calm"
	local disaster = currentDisaster()
	local left = secondsLeft()
	local covered = isCovered()

	if not disaster or phase == "Calm" then
		panel.showWarning(nil)
		panel.showNext(if left and not covered then `Next disaster in {clock(left)}` else nil)
		HudController.setAlert(nil, "#FFFFFF")
		return
	end
	panel.showNext(nil)
	local countdown = clock(left or 0)
	-- The bar on a phone has room for the time alone.
	local short = Layers.isOpen("Build") or Layers.isOpen("Results")
	HudController.setAlert(
		if not covered or phase == "Recovery"
			then nil
			elseif short then countdown
			else `{disaster.displayName} {PHASE_WORDS[phase]} {countdown}`,
		disaster.colorHex
	)
	if covered then
		panel.showWarning(nil)
		return
	end

	local done: { [string]: boolean } = {}
	for _, id in string.split(localPlayer:GetAttribute("Checks") :: string? or "", ",") do
		done[id] = true
	end
	local checks = {}
	if phase == "Preparation" then
		for _, check in disaster.checks do
			table.insert(checks, { label = check.label, done = done[check.id] == true })
		end
	end
	local status: string?, mood: DisasterPanel.Mood = nil, "Good"
	if phase == "Recovery" then
		status = "It is over. Repair, clear the rubble and collect what is left."
	else
		status, mood = statusOf(phase)
	end
	panel.showWarning({
		name = disaster.displayName,
		colorHex = disaster.colorHex,
		countdown = if phase == "Recovery" then "" else countdown,
		phase = PHASE_WORDS[phase],
		advice = if phase == "Preparation" then disaster.advice else nil,
		status = status,
		mood = mood,
		checks = checks,
		warmth = localPlayer:GetAttribute("Warmth") :: number?,
	})
end

-- The lamp on the siren tower in the hub.
local function setBeacon(on: boolean)
	local tower = Workspace:FindFirstChild("SirenTower", true)
	local beacon = tower and tower:FindFirstChild("Beacon")
	if beacon and beacon:IsA("BasePart") then
		beacon.Color = Color3.fromHex(if on then "#FFF2C8" else "#FF7A59")
	end
end

local function siren(seconds: number, count: any)
	local stopAt = os.clock() + seconds
	local high = false
	while os.clock() < stopAt and state:GetAttribute("Count") == count do
		high = not high
		Audio.play("Siren", 1, if high then 1.35 else 1)
		setBeacon(high)
		task.wait(BEEP_SECONDS)
	end
	setBeacon(false)
end

local function onPhase()
	local phase = state:GetAttribute("Phase")
	local disaster = currentDisaster()
	local left = secondsLeft() or 0
	if phase == "Calm" or not disaster then
		Sky.set(nil)
		Water.setSurface(0)
		return
	end
	if phase == "Recovery" then
		Sky.set(nil)
		Water.setSurface(0)
		return
	end
	Sky.set(disaster.sky)
	if phase == "Preparation" then
		panel.announce(disaster.displayName, disaster.warning, disaster.colorHex, ANNOUNCE_SECONDS)
		local count = state:GetAttribute("Count")
		task.spawn(siren, math.min(SIREN_SECONDS, left), count)
		task.delay(left - SIREN_LAST_SECONDS, function()
			if state:GetAttribute("Phase") == "Preparation" then
				siren(SIREN_LAST_SECONDS, count)
			end
		end)
	elseif phase == "Active" then
		panel.announce(`{disaster.displayName}!`, disaster.advice, disaster.colorHex, 2.5)
		Water.setSurface(disaster.sky.surfaceWaterStuds)
	end
end

local function count(number: number, word: string): string
	return if number == 1 then `1 {word}` else `{number} {word}s`
end

local function hideResults()
	local selected = GuiService.SelectedObject
	if selected and selected == panel.resultButton() then
		GuiService.SelectedObject = nil
	end
	panel.hideResults()
	Layers.set("Results", false)
end

local function showResult(result: any)
	local disaster = DisasterRules.get(result.disasterId)
	if not disaster then
		return
	end
	local lines: { string } = {}
	if result.protected then
		table.insert(lines, "Disasters cannot hurt you during your first minutes here.")
		if not result.rewardText then
			table.insert(lines, "Go underground when the siren sounds to earn a reward as well.")
		end
	elseif result.survived and result.sheltered then
		table.insert(lines, "You stayed in shelter. Bonus!")
	elseif result.survived then
		table.insert(lines, "Take shelter next time for a bonus.")
	else
		table.insert(lines, "You keep a quarter of the reward. Your bunker is still yours.")
	end
	if result.broken > 0 then
		table.insert(
			lines,
			`{count(result.damaged, "structure")} damaged, {result.broken} stopped working. Repair them.`
		)
	elseif result.damaged > 0 then
		table.insert(
			lines,
			`{count(result.damaged, "structure")} damaged, but all still work. Bonus!`
		)
	elseif result.intact and not result.protected then
		table.insert(lines, "Your bunker took no damage. Bonus!")
	end
	local names: { string } = result.survivors
	if result.players > 1 then
		local shown = table.concat(names, ", ", 1, math.min(#names, MOST_NAMES))
		local more = if #names > MOST_NAMES then ` and {#names - MOST_NAMES} more` else ""
		table.insert(
			lines,
			if #names > 0
				then `{#names} of {result.players} made it: {shown}{more}`
				else "Nobody made it this time."
		)
	end
	local company: { string } = result.companions
	if #company > 0 then
		table.insert(
			lines,
			`You sheltered with {table.concat(company, ", ", 1, math.min(#company, MOST_NAMES))}. Bonus!`
		)
	end
	if result.rescues > 0 then
		table.insert(lines, `You helped {count(result.rescues, "player")} up.`)
	end
	if result.hard and result.survived then
		table.insert(lines, "Hard mode: a larger reward.")
	end
	if result.firstTime then
		table.insert(lines, "Your first one of these! It is now in your encyclopedia.")
	end

	resultCount += 1
	local shownNow = resultCount
	panel.showResults({
		title = if result.survived
			then `You survived the {disaster.displayName}!`
			else `Knocked out by the {disaster.displayName}`,
		good = result.survived,
		lines = lines,
		reward = if result.rewardText then `+ {result.rewardText}` else nil,
		canRepair = result.damaged > 0,
	})
	Layers.set("Results", true)
	-- Only when it takes nothing out of the player's hands.
	if
		DeviceController.current() == "Gamepad"
		and not GuiService.SelectedObject
		and not Layers.isOpen("Build")
	then
		GuiService.SelectedObject = panel.resultButton()
	end
	task.delay(RESULT_SECONDS, function()
		if shownNow == resultCount then
			hideResults()
		end
	end)
end

-- What `show` in a disaster's module can ask for.
local effects: { [string]: (...any) -> () } = {
	Strike = Strikes.strike,
	Rockfall = Strikes.rockfall,
	Spark = Strikes.spark,
	Shake = function(amount: number, seconds: number)
		Shake.add(amount, seconds)
		Audio.play("Impact", 0.8, 0.7)
	end,
}

function DisasterController.Start()
	panel = DisasterPanel.new(localPlayer:WaitForChild("PlayerGui"), {
		close = hideResults,
		repair = function()
			hideResults()
			MenuController.open("Bunker")
		end,
	})
	panel.onHeight(HudController.setTop)
	Layers.Changed:Connect(function()
		if state then
			refresh()
		end
	end)

	Sky.start()
	Water.start()
	Shake.start()
	NetworkController.listen("DisasterEffect", function(kind: string, ...: any)
		local effect = effects[kind]
		if effect then
			effect(...)
		end
	end)
	NetworkController.listen("DisasterResult", showResult)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local rubble = prompt:FindFirstAncestorWhichIsA("Model")
		if prompt.Name == "RubblePrompt" and rubble then
			NetworkController.send(
				"ClearRubble",
				rubble:GetAttribute("PlotId"),
				rubble:GetAttribute("RubbleId")
			)
		end
	end)

	task.spawn(function()
		state = ReplicatedStorage:WaitForChild("Disaster")
		state:GetAttributeChangedSignal("Phase"):Connect(onPhase)
		onPhase()
		while true do
			refresh()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return DisasterController
