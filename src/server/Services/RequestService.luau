--!strict
-- One player asking another for something, which happens only when the other says yes. The question goes
-- out as SocialRequest: id, kind, who asks, and how long there is to answer. The words are ours, so
-- players cannot send each other any text.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SocialConfig = require(ReplicatedStorage.Shared.Config.SocialConfig)
local NetworkService = require(script.Parent.NetworkService)
local VisitService = require(script.Parent.VisitService)

type Request = { from: Player, to: Player, kind: string, endsAt: number, accept: () -> () }

local RequestService = { Name = "RequestService" }

local requests: { [string]: Request } = {}
local askedAt: { [string]: number } = {}

-- `accept` runs if the other player agrees in time. It must check again that everything still holds.
function RequestService.ask(
	from: Player,
	to: Player,
	kind: "Trade" | "Blueprint",
	detail: string,
	accept: () -> ()
)
	local now = os.clock()
	local key = `{from.UserId}>{to.UserId}`
	local wait = (askedAt[key] or -math.huge) + SocialConfig.askAgainSeconds - now
	if wait > 0 then
		return NetworkService.notify(
			from,
			"Bad",
			`Give {to.DisplayName} {math.ceil(wait)} seconds before you ask again`
		)
	end
	askedAt[key] = now
	-- Someone who does not want to be asked is simply not asked. The other player is told the same as
	-- when nobody answers.
	if
		to:GetAttribute("Setting_TradeRequests") ~= false and not VisitService.isBlocked(to, from)
	then
		local id = HttpService:GenerateGUID(false)
		requests[id] = {
			from = from,
			to = to,
			kind = kind,
			endsAt = now + SocialConfig.requestSeconds,
			accept = accept,
		}
		NetworkService.tell(to, "SocialRequest", {
			id = id,
			kind = kind,
			fromUserId = from.UserId,
			fromName = from.DisplayName,
			detail = detail,
			seconds = SocialConfig.requestSeconds,
		})
		task.delay(SocialConfig.requestSeconds, function()
			requests[id] = nil
		end)
	end
	NetworkService.notify(from, "Good", `Asked {to.DisplayName}`)
end

function RequestService.Init()
	NetworkService.bind("AnswerRequest", function(player: Player, id: string, yes: boolean)
		local request = requests[id]
		if not request or request.to ~= player then
			return
		end
		requests[id] = nil
		if os.clock() > request.endsAt or not request.from.Parent then
			return
		end
		if yes then
			request.accept()
		else
			NetworkService.notify(request.from, "Bad", `{player.DisplayName} said no`)
		end
	end)
end

function RequestService.Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		for id, request in table.clone(requests) do
			if request.from == player or request.to == player then
				requests[id] = nil
			end
		end
		-- askedAt stays, so that leaving and coming back is no way around the wait.
	end)
end

return RequestService
