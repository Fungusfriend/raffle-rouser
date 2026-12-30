-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks the timed action: how long it takes, when it stops, its sounds, and that the server can rebuild it from its
-- fields. Run tests/run-tests.ps1.
package.path = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]+$") .. "/?.lua;" .. package.path
local T = require "stubs"
local eq = T.eq

CharacterActionAnims = { Craft = "Craft" }
require "TimedActions/RaffleRouserAction"
local RR = RaffleRouser

local amy = T.newPlayer("amy")
local pen, bowl = T.givePen(amy), T.giveBowl(amy)
local function new(kind, quantity)
    return RaffleRouserAction:new(amy, bowl.id, kind, "Jane", quantity, 0, "id")
end

-- Every parameter of new() is a field of the same name: the server gets nothing else.
local source = T.read("lua/shared/TimedActions/RaffleRouserAction.lua")
local action = new("add", 20)
for parameter in source:match("RaffleRouserAction:new%((.-)%)"):gmatch("%w+") do
    eq("field " .. parameter, action[parameter] ~= nil, true)
end
eq("a global named as its Type", _G[RaffleRouserAction.Type], RaffleRouserAction)

eq("20 tickets take 10 s", action:getDuration(), 500)
eq("moods don't change it", action:adjustMaxTime(500), 500)
eq("removing too", new("remove", 20):getDuration(), 500)
eq("a draw takes 3 s", new("draw", 0):getDuration(), 150)
SandboxVars.RaffleRouser.TicketSeconds = 0
eq("no time", new("add", 20):getDuration(), 1)
SandboxVars.RaffleRouser.TicketSeconds = nil
for _, bad in ipairs({ -5, 0.5, "x", 0 / 0 }) do
    eq("forged quantity " .. tostring(bad), new("add", bad):getDuration(), 1)
end

eq("valid", action:isValid(), true)
amy.dark = true
eq("not in the dark", action:isValid(), false)
action:isValid()
eq("says why, once", #amy.halo .. amy.halo[1], "1bad: ContextMenu_TooDark")
eq("removing works in the dark", new("remove", 1):isValid(), true)
eq("so does drawing", new("draw", 0):isValid(), true)
amy.dark = nil
pen.tags.write = nil
eq("not without a pen", new("add", 1):isValid(), false)
pen.tags.pencil = true
eq("a pencil by its old tag", new("add", 1):isValid(), true)
local speed = 10
amy.vehicle = { isDriver = function() return true end, isEngineRunning = function() return true end,
    getSpeed2D = function() return speed end }
eq("not while driving", new("add", 1):isValid(), false)
speed = 0
eq("but in a parked car", new("add", 1):isValid(), true)
amy.vehicle = nil
amy.inventory:Remove(bowl)
eq("not without the bowl", new("draw", 0):isValid(), false)
amy.inventory:AddItem(bowl)

-- Sounds
local draw = new("draw", 0)
draw:start()
draw:update()
eq("rustles", table.concat(amy.sounds, " "), "RummageInInventory")
amy.playing = nil
draw:update()
eq("goes on rustling", table.concat(amy.sounds, " "), "RummageInInventory RummageInInventory")
draw:stop()
eq("canceling stops it, without paper", table.concat(amy.sounds, " "), "RummageInInventory RummageInInventory stop")
amy.sounds = {}
draw = new("draw", 0)
draw:start()
draw:perform()
eq("then the paper", table.concat(amy.sounds, " "), "RummageInInventory stop MapOpen")
eq("the base class is told", table.concat(T.calls, ", "), "base stop, base perform")
amy.sounds = {}
action = new("add", 1)
action:start()
action:perform()
eq("adding is quiet", #amy.sounds, 0)

local got
RR.Server = { finishAction = function(player, args)
    got = args
    return false
end }
eq("the server's answer is the action's", new("add", 2):complete(), false)
eq("what the server is given", got.action .. got.bowl .. got.name .. got.quantity .. got.prize .. got.request,
    "add" .. bowl.id .. "Jane20id")

T.done()
