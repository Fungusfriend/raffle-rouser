-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: adding tickets, removing tickets, and drawing one.

    In multiplayer the server makes its own copy of the action by calling new() with the fields named like its
    parameters (NetTimedAction, build 27379912), so a field must keep its parameter's name. The server times the copy
    itself and then calls complete(), so a client can't skip the wait. The sounds play on the player's own machine and
    the game passes them on to players nearby. They don't attract zombies: that takes a world sound.
]]

require "TimedActions/ISBaseTimedAction"
require "RaffleRouser/Core"
local RR = RaffleRouser

RaffleRouserAction = ISBaseTimedAction:derive("RaffleRouserAction")

local UNITS_PER_SECOND = 50 -- the server counts 20 ms for each unit of an action's time
local RUSTLE = "RummageInInventory" -- what moving an item plays. It loops until it's stopped.
local PAPER = "MapOpen"

-- Why the action can't go on, as a translation key, or nil. Only the client asks. The server checks at the end.
function RaffleRouserAction:findProblem()
    if not RR.findBowl(self.character, self.bowl) then return "IGUI_RaffleRouser_NoBowl" end
    if self.kind ~= "add" then return nil end
    -- As for writing on literature: not at the wheel of a moving vehicle.
    local vehicle = self.character:getVehicle()
    if vehicle and vehicle:isDriver(self.character) and vehicle:isEngineRunning() and vehicle:getSpeed2D() ~= 0 then
        return "IGUI_RaffleRouser_Driving"
    end
    return RR.writingProblem(self.character)
end

function RaffleRouserAction:isValid()
    local problem = self:findProblem()
    if not problem then return true end
    if not self.toldWhy then
        self.toldWhy = true
        HaloTextHelper.addBadText(self.character, getText(problem))
    end
    return false
end

function RaffleRouserAction:startRustle()
    if self.kind == "draw" then self.sound = self.character:playSound(RUSTLE) end
end

function RaffleRouserAction:stopRustle()
    if self.sound then self.character:stopOrTriggerSound(self.sound) end
    self.sound = nil
end

function RaffleRouserAction:start()
    self:setActionAnim(self.kind == "add" and CharacterActionAnims.Craft or "TransferItemOnSelf")
    self:setOverrideHandModels(nil, nil)
    self:startRustle()
end

function RaffleRouserAction:update()
    if self.sound and not self.character:getEmitter():isPlaying(self.sound) then self:startRustle() end
end

---@diagnostic disable-next-line: duplicate-set-field
function RaffleRouserAction:stop()
    self:stopRustle()
    ISBaseTimedAction.stop(self)
end

---@diagnostic disable-next-line: duplicate-set-field
function RaffleRouserAction:perform()
    self:stopRustle()
    if self.kind == "draw" then self.character:playSound(PAPER) end
    ISBaseTimedAction.perform(self)
end

-- On the server, or in single player. False makes the client stop the action instead of finishing it.
function RaffleRouserAction:complete()
    return RR.Server.finishAction(self.character, {
        action = self.kind, bowl = self.bowl, request = self.request, name = self.ticketName,
        quantity = self.quantity, prize = self.prize,
    })
end

function RaffleRouserAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    local seconds = RR.option("DrawSeconds")
    if self.kind ~= "draw" then seconds = RR.option("TicketSeconds") * self.quantity end
    return math.max(1, seconds * UNITS_PER_SECOND)
end

-- The options are in real seconds, so moods, wounds, and temperature don't change them.
function RaffleRouserAction:adjustMaxTime(maxTime)
    return maxTime
end

-- kind: "add", "remove", or "draw". bowl: the item's ID. prize: the number of the prize to draw for, or 0.
-- request: the ID that the server knows a repeated request by.
---@diagnostic disable-next-line: duplicate-set-field
function RaffleRouserAction:new(character, bowl, kind, ticketName, quantity, prize, request)
    local o = ISBaseTimedAction.new(self, character)
    o.bowl = bowl
    o.kind = kind
    o.ticketName = ticketName
    -- A client can send anything here. Without a real quantity there's nothing to time, and complete() refuses it.
    o.quantity = RR.isWhole(quantity, 1) and quantity or 0
    o.prize = prize
    o.request = request
    o.maxTime = o:getDuration()
    return o
end

return RaffleRouserAction
