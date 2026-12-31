-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks the markings on a bowl that was a Raffle Bowl, with the Item Personalization mod (from its version 0.21.0), with
-- an older version, and without it. The mod is a stand-in here: its own tests cover which marking goes to which part.
-- Run tests/run-tests.ps1.
package.path = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]+$") .. "/?.lua;" .. package.path
local T = require "stubs"
local eq = T.eq
ItemPersonalization = nil
require "RaffleRouser/Server"
require "RaffleRouser/Recipes"
local RR = RaffleRouser
local MARKS = "condition:ItemPersonalization_Marks"

triggerEvent("OnInitGlobalModData", true)
local amy = T.newPlayer("amy")
T.givePen(amy)

local function recipeData(consumed, created)
    return { getAllConsumedItems = function() return T.list(consumed) end,
        getAllCreatedItems = function() return T.list(created) end }
end

-- A Raffle Bowl made from a bowl with an etching. marks: what's on the Raffle Bowl since.
local function raffleBowl(marks)
    local source = instanceItem("Base.Bowl")
    source.modData[MARKS] = { { method = "etch", text = "a rose" } }
    local made = T.giveBowl(amy)
    RR.onMakeBowl(recipeData({ source, instanceItem("Base.SheetPaper2") }, { made }), amy)
    made.modData[MARKS] = marks
    return made
end

local function recycled(bowl)
    RR.onRecycleBowl(recipeData({ bowl }, {}), amy)
    return T.sentItems[#T.sentItems]
end

-- The markings' texts and parts, such as "a rose=:Base.Bowl whole=nil".
local function marksOf(item)
    local out = {}
    for i, mark in ipairs(item.modData[MARKS]) do out[i] = mark.text .. "=" .. tostring(mark.part) end
    return table.concat(out, " ")
end

local function linked()
    return { { method = "etch", text = "a rose", part = ":Base.Bowl" },
        { method = "score", text = "a note", part = ":Base.SheetPaper2" },
        { method = "paint", text = "a star", color = { r = 1 } } }
end
local ALL = "a rose=:Base.Bowl a note=:Base.SheetPaper2 a star=nil"

-- Without the mod: nothing to register, and every marking is copied.
triggerEvent("OnGameBoot")
eq("without it: not made up", ItemPersonalization, nil)
eq("without it: all markings", marksOf(recycled(raffleBowl(linked()))), ALL)

-- An older version, without parts.
ItemPersonalization = {}
triggerEvent("OnGameBoot")
eq("older version: nothing registered", next(ItemPersonalization), nil)
eq("older version: all markings", marksOf(recycled(raffleBowl(linked()))), ALL)

-- With it. It loads after Raffle-Rouser here, since that's the order that could go wrong.
local calls = 0
ItemPersonalization = { SEPARABLE_TYPES = { ["Base.Scythe"] = true } }
-- In place of item's markings: those on its part, now without the part, and those on the whole of source.
function ItemPersonalization.giveBackMarks(source, item)
    calls = calls + 1
    local kept = {}
    for _, mark in ipairs(source:getModData()[MARKS]) do
        if not mark.part or mark.part == ":" .. item:getFullType() then
            kept[#kept + 1] = { method = mark.method, text = mark.text, color = mark.color }
        end
    end
    item:getModData()[MARKS] = kept
    return #kept > 0
end
triggerEvent("OnGameBoot")
eq("a Raffle Bowl comes apart", ItemPersonalization.SEPARABLE_TYPES[RR.BOWL], true)
eq("other types are left alone", ItemPersonalization.SEPARABLE_TYPES["Base.Scythe"], true)

local back = recycled(raffleBowl(linked()))
eq("recycled: the bowl's and the whole's, not the paper's", marksOf(back), "a rose=nil a star=nil")
eq("recycled: its type", back.fullType, "Base.Bowl")
eq("only the paper was marked: none", marksOf(recycled(raffleBowl({ linked()[2] }))), "")
eq("removed ones stay removed", marksOf(recycled(raffleBowl({}))), "")
eq("made before parts were known: all", marksOf(recycled(raffleBowl({ { text = "a rose" }, { text = "a note" } }))),
    "a rose=nil a note=nil")
calls = 0
eq("never handed on: the original's", marksOf(recycled(raffleBowl(nil))), "a rose=nil")
eq("something else there is ignored", marksOf(recycled(raffleBowl("x"))), "a rose=nil")
eq("both without asking the mod", calls, 0)

-- A raffle that outlives its bowl goes on in a new Raffle Bowl, which still knows the parts. Then it's finished.
local requests = 0
local function command(name, args)
    requests = requests + 1
    args.request = "q" .. requests
    triggerEvent("OnClientCommand", RR.ID, name, amy, args)
    return T.lastTo(amy, "result").ok
end
local bowl = raffleBowl(linked())
eq("starts", command("start", { bowl = bowl.id, title = "Car", cap = 5 }), true)
amy.inventory:Remove(bowl)
local replacement = recycled(bowl)
eq("a new Raffle Bowl", replacement.fullType, RR.BOWL)
eq("it keeps all markings and their parts", marksOf(replacement), ALL)
eq("without asking the mod", calls, 0)
requests = requests + 1
eq("sells", RR.Server.finishAction(amy, { action = "add", bowl = replacement.id, name = "Jane", quantity = 1,
    request = "q" .. requests }), true)
eq("closes", command("close", { bowl = replacement.id }), true)
requests = requests + 1
eq("draws", RR.Server.finishAction(amy, { action = "draw", bowl = replacement.id, prize = 0,
    request = "q" .. requests }), true)
eq("finishes", command("finish", { bowl = replacement.id }), true)
back = T.sentItems[#T.sentItems]
eq("finished: a bowl, without the paper's markings", back.fullType .. " " .. marksOf(back), "Base.Bowl a rose=nil a star=nil")

T.done()
