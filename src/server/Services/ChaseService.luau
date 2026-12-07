--!strict
-- The chase layer on top of stealing (3.2, 3.3, 3.6): hot pursuit for the robbed
-- owner, bounties (friends of the victim, heat), heat and Most Wanted, steal and
-- defence streaks with in-session titles, revenge and the comeback grab bonus.
-- Everything public lives in player attributes so every client can show it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(ReplicatedStorage.Shared.Net)
local Chase = require(ReplicatedStorage.Shared.Config.Chase)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local ChaseMath = require(ReplicatedStorage.Shared.Util.ChaseMath)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local DataService = require(script.Parent.DataService)
local StallService = require(script.Parent.StallService)
local StealService = require(script.Parent.StealService)
local NotifyService = require(script.Parent.NotifyService)

local ChaseService = {}

local heatCooledAt: { [Player]: number } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function num(player: Player, name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function moment(payload: Types.MomentPayload)
	Net.re("Moment"):FireAllClients(payload)
end

local function setHeat(player: Player, heat: number)
	local before = num(player, "Heat")
	player:SetAttribute("Heat", heat)
	player:SetAttribute("Bounty", ChaseMath.heatBounty(heat))
	player:SetAttribute("MostWanted", heat >= Chase.mostWantedAt)
	heatCooledAt[player] = os.clock()
	if heat >= Chase.mostWantedAt and before < Chase.mostWantedAt then
		NotifyService.announce(`{player.DisplayName} is MOST WANTED! Catch them for a big bounty!`, "Legendary")
	elseif heat >= Chase.heatBountyFrom and before < Chase.heatBountyFrom then
		NotifyService.announce(
			`Bounty on {player.DisplayName}: {Format.coins(ChaseMath.heatBounty(heat))} coins!`,
			"Epic"
		)
	end
end

ChaseService.setHeat = setHeat

local function clearTitle(player: Player, title: string)
	if player:GetAttribute("Title") == title then
		player:SetAttribute("Title", nil)
	end
end

local function pay(player: Player, amount: number, why: string)
	if amount > 0 then
		DataService.addCoins(player, amount, why)
	end
end

local function onStart(carry: StealService.Carry)
	local thief = carry.thief
	setHeat(thief, ChaseMath.addHeat(num(thief, "Heat"), 1))
	local victim = carry.victim
	if victim and thief:GetAttribute("RevengeOn") == victim.UserId and now() < num(thief, "RevengeUntil") then
		thief:SetAttribute("RevengeOn", nil)
		thief:SetAttribute("RevengeUntil", nil)
		thief:SetAttribute("RevengeCarry", true)
		moment({ kind = "revenge", userId = thief.UserId, otherUserId = victim.UserId, itemId = carry.itemId })
		NotifyService.announce(`REVENGE! {thief.DisplayName} is taking it back from {victim.DisplayName}!`, "Legendary")
	end
end

local function onDeliver(carry: StealService.Carry)
	local thief = carry.thief
	local value = Economy.sellValue(carry.itemId)
	local streak = num(thief, "StealStreak") + 1
	thief:SetAttribute("StealStreak", streak)
	if streak == Chase.stealStreak then
		thief:SetAttribute("Title", Chase.stealStreakTitle)
		pay(thief, Chase.stealStreakBonus, "streak")
		NotifyService.announce(`{thief.DisplayName} is a {Chase.stealStreakTitle}!`, "Epic")
	end
	if thief:GetAttribute("MostWanted") == true then
		local bonus = math.floor(value * Chase.mostWantedDeliveryBonus)
		pay(thief, bonus, "mostWanted")
		NotifyService.notify(thief, "success", `Most Wanted delivery bonus: {Format.coins(bonus)} coins!`)
	end
	if thief:GetAttribute("RevengeCarry") == true and carry.victim then
		thief:SetAttribute("RevengeCarry", nil)
		NotifyService.announce(`{thief.DisplayName} got revenge on {carry.victim.DisplayName}!`, "Legendary")
	end
	local victim = carry.victim
	if victim then
		victim:SetAttribute("DefenceStreak", 0)
		clearTitle(victim, Chase.defenceStreakTitle)
		victim:SetAttribute("RevengeOn", thief.UserId)
		victim:SetAttribute("RevengeUntil", now() + Chase.revengeSeconds)
		NotifyService.notify(
			victim,
			"warning",
			`Steal from {thief.DisplayName} within {Format.duration(Chase.revengeSeconds)} for REVENGE: faster grabs!`
		)
	end
end

local function onCatch(carry: StealService.Carry, catcher: Player)
	local thief = carry.thief
	local bounty = num(thief, "Bounty")
	if catcher ~= carry.victim then
		bounty += ChaseMath.friendBounty(Economy.sellValue(carry.itemId))
	end
	if bounty > 0 then
		pay(catcher, bounty, "bounty")
		NotifyService.notify(catcher, "success", `Bounty: {Format.coins(bounty)} coins!`)
	end
	setHeat(thief, 0)
	thief:SetAttribute("StealStreak", 0)
	thief:SetAttribute("RevengeCarry", nil)
	clearTitle(thief, Chase.stealStreakTitle)
	local streak = num(catcher, "DefenceStreak") + 1
	catcher:SetAttribute("DefenceStreak", streak)
	if streak == Chase.defenceStreak then
		catcher:SetAttribute("Title", Chase.defenceStreakTitle)
		NotifyService.announce(`{catcher.DisplayName} is the {Chase.defenceStreakTitle}!`, "Epic")
	end
end

-- Revenge and comeback shorten grabs for one player.
local function grabMultiplier(player: Player, stall: StallService.Stall): number
	local m = player:GetAttribute("GrabTimeMultiplier")
	local scale = workspace:GetAttribute("GrabTimeScale") -- Blackout: everyone steals faster
	local multiplier = (if type(m) == "number" then m else 1) * (if type(scale) == "number" then scale else 1)
	local owner = stall.owner
	if owner and player:GetAttribute("RevengeOn") == owner.UserId and now() < num(player, "RevengeUntil") then
		multiplier *= Chase.revengeGrabMultiplier
	end
	return multiplier
end

local lastComeback = 0

local function tick()
	local t = now()
	-- Hot pursuit for every robbed owner, growing with the chase
	local pursuing: { [Player]: number } = {}
	for thief, carry in StealService.activeCarries() do
		local victim = carry.victim
		if victim and victim.Parent then
			victim:SetAttribute("PursuitBonus", ChaseMath.pursuitBonus(t - carry.startedAt))
			victim:SetAttribute("PursuingUserId", thief.UserId)
			pursuing[victim] = thief.UserId
		end
	end
	for _, player in Players:GetPlayers() do
		if not pursuing[player] and player:GetAttribute("PursuingUserId") ~= nil then
			player:SetAttribute("PursuitBonus", nil)
			player:SetAttribute("PursuingUserId", nil)
		end
		-- Heat cools off slowly
		local heat = num(player, "Heat")
		if heat > 0 and os.clock() - (heatCooledAt[player] or 0) >= Chase.heatDecaySeconds then
			setHeat(player, heat - 1)
		end
	end
	-- Comeback: the lowest-income player gets slightly shorter grabs
	if os.clock() - lastComeback >= Chase.comebackCheckSeconds then
		lastComeback = os.clock()
		local incomes: { [Player]: number } = {}
		for _, player in DataService.loadedPlayers() do
			local data = DataService.get(player)
			if data then
				incomes[player] = Economy.income(data.display, data.items)
			end
		end
		local lowest = ChaseMath.lowestIncome(incomes)
		for player in incomes do
			player:SetAttribute("GrabTimeMultiplier", if player == lowest then Chase.comebackGrabMultiplier else nil)
		end
	end
end

function ChaseService.init()
	StealService.onStarted(onStart)
	StealService.onDelivered(onDeliver)
	StealService.onCaught(onCatch)
	StealService.hooks.grabMultiplier = grabMultiplier
	Players.PlayerRemoving:Connect(function(player)
		heatCooledAt[player] = nil
	end)
end

function ChaseService.start()
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(tick :: any)
			if not ok then
				warn("[ChaseService] tick failed: " .. tostring(err))
			end
		end
	end)
end

return ChaseService
