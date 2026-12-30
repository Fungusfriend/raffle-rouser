-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks that both sides work in one process, as in single player: a command and its answer arrive as events at once.
-- Run tests/run-tests.ps1.
package.path = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]+$") .. "/?.lua;" .. package.path
local T = require "stubs"
local eq = T.eq
T.server, T.client = false, false
ISTimedActionQueue = { add = function(action) action:complete() end }
sendServerCommand = function() error("not on a server") end
syncItemFields, sendAddItemToContainer = sendServerCommand, sendServerCommand
sendRemoveItemFromContainer = sendServerCommand
sendClientCommand = function(player, module, command, args) triggerEvent("OnClientCommand", module, command, player, args) end

require "RaffleRouser/Server"
require "RaffleRouser/Announce"
local RR = RaffleRouser
triggerEvent("OnInitGlobalModData", true)

local amy = T.newPlayer("amy")
rawset(amy, "getRole", function() return nil end)
T.givePen(amy)
local bowl = T.giveBowl(amy)
local answer
local function onResult(ok, text) answer = ok or text end

SandboxVars.RaffleRouser.WhoCanStart = 3
RR.Net.send(amy, "start", { bowl = bowl.id, title = "", cap = 5 }, onResult)
eq("the player is their own staff; the reason comes back", answer, "Give the raffle a name.")
RR.Net.send(amy, "start", { bowl = bowl.id, title = "Car", cap = 5 }, onResult)
eq("starts", tostring(answer) .. bowl.name, "trueRaffle Bowl (Car)")
RR.Net.startAction(amy, { action = "add", bowl = bowl.id, name = "Jane", quantity = 2 }, onResult)
eq("sells", #RR.Store.all()[1].tickets, 2)
eq("announces", amy.halo[#amy.halo], "adds two tickets to the Car raffle.")
RR.Net.startAction(amy, { action = "draw", bowl = bowl.id, prize = 0 })
eq("a refusal without a window", amy.halo[#amy.halo], "bad: Close entries first.")
RR.Net.send(amy, "close", { bowl = bowl.id })
RR.Net.startAction(amy, { action = "draw", bowl = bowl.id, prize = 0 })
eq("draws", amy.inventory:countOf(RR.TICKET), 1)
RR.Net.send(amy, "finish", { bowl = bowl.id })
eq("finishes", amy.inventory:countOf("Base.Bowl") .. amy.inventory:countOf(RR.BOWL), "10")

T.done()
