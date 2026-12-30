-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: asks the server, and hands its answers on. Every request has an ID, which comes back with its result.
]]

require "RaffleRouser/Core"
require "RaffleRouser/Options"
require "TimedActions/RaffleRouserAction"
local RR = RaffleRouser

RR.Net = RR.Net or {}
local Net = RR.Net

Net.active = false -- whether the server has any raffle
local pending = {} -- request ID: { player, onResult }
local receivers = {}
local asking = {} -- player number: { at, request } of the action they asked to start, until the answer comes
local ANSWER_TIMEOUT_MS = 5000

function Net.reasonText(reason)
    return getText(reason[1], reason[2], reason[3])
end

-- onResult(ok, text): optional. Without it, a refusal shows above the player's head. text says why.
function Net.send(player, command, args, onResult)
    args = args or {}
    args.request = args.request or RR.newId()
    pending[args.request] = { player = player, onResult = onResult }
    sendClientCommand(player, RR.ID, command, args)
end

-- Asks whether an action can work, and starts it if so. args: action, bowl, and name and quantity, or prize.
-- Does nothing while the player waits for an answer: a double-click would otherwise sell or draw twice.
function Net.startAction(player, args, onResult)
    local playerNum, now = player:getPlayerNum(), getTimestampMs()
    if asking[playerNum] and now - asking[playerNum].at < ANSWER_TIMEOUT_MS then return end
    args.request = RR.newId()
    asking[playerNum] = { at = now, request = args.request }
    Net.send(player, "prepare", args, function(ok, text)
        local latest = asking[playerNum]
        if not latest or latest.request ~= args.request then return end -- too late: they asked again since
        asking[playerNum] = nil
        if onResult then onResult(ok, text) elseif not ok then HaloTextHelper.addBadText(player, text) end
        if not ok then return end
        ISTimedActionQueue.add(RaffleRouserAction:new(player, args.bowl, args.action, args.name or "",
            args.quantity or 0, args.prize or 0, args.request))
    end)
end

function Net.onReceive(command, receiver)
    receivers[command] = receiver
end

-- The player who asked. Answers to split screen players all arrive at the same machine.
function Net.playerOf(request)
    return request and pending[request] and pending[request].player or getSpecificPlayer(0)
end

Net.onReceive("active", function(args) Net.active = args.active == true end)

Net.onReceive("result", function(args)
    local player, asked = Net.playerOf(args.request), args.request and pending[args.request]
    if args.request then pending[args.request] = nil end
    local text = not args.ok and args.reason and Net.reasonText(args.reason) or nil
    if asked and asked.onResult then
        asked.onResult(args.ok == true, text)
    elseif text and player then
        HaloTextHelper.addBadText(player, text)
    end
end)

local function onServerCommand(module, command, args)
    if module == RR.ID and receivers[command] then receivers[command](args or {}) end
end
Events.OnServerCommand.Add(onServerCommand)

-- The server can't be asked before the player is in the world.
local function askOnce()
    local player = getSpecificPlayer(0)
    if not player then return end
    Events.OnTick.Remove(askOnce)
    Net.send(player, "hello")
end
Events.OnGameStart.Add(function() Events.OnTick.Add(askOnce) end)

return Net
