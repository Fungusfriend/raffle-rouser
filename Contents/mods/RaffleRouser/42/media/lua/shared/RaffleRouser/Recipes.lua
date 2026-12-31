-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: what the two recipes in RaffleRouser.txt call.
    OnTest runs on the client (what the menu offers) and again on the server. OnCreate runs only on the server, or in
    single player: after the products were handed out, and before the used items are taken away (ISHandcraftAction,
    build 27379912).
]]

require "RaffleRouser/Core"
local RR = RaffleRouser

local PAPER = "Base.SheetPaper2"

-- Blank paper only, so crafting never destroys a note. A title makes it a note too.
local function isBlank(paper)
    return paper:isEmptyPages() and not paper:getLockedBy() and not paper:isCustomName()
end

function RR.onTestMake(item, character)
    if item:getFullType() == PAPER then return isBlank(item) end
    if not RR.isPlainBowl(item) then return false end
    local fluid = item:getFluidContainer()
    return not fluid or fluid:isEmpty()
end

function RR.onTestRecycle(item, character)
    if not RR.isBowl(item) then return true end
    -- The server goes by its own raffles, not by what the bowl says.
    if RR.Server then return RR.Server.raffleOn(item) == nil end
    local data = RR.bowlData(item)
    return not (data and data.raffle)
end

local function firstOf(items, test)
    for i = 0, items:size() - 1 do
        if test(items:get(i)) then return items:get(i) end
    end
    return nil
end

function RR.onMakeBowl(craftRecipeData, character)
    if not RR.Bowls then return end
    local bowl = firstOf(craftRecipeData:getAllCreatedItems(), RR.isBowl)
    local source = firstOf(craftRecipeData:getAllConsumedItems(), RR.isPlainBowl)
    if bowl and source then RR.Bowls.recordOriginal(character, bowl, source) end
end

function RR.onRecycleBowl(craftRecipeData, character)
    if not RR.Bowls then return end
    local bowl = firstOf(craftRecipeData:getAllConsumedItems(), RR.isBowl)
    if bowl then RR.Server.recycle(character, bowl) end
end

-- Tells the Item Personalization mod, if it's there, that a Raffle Bowl comes apart again. Its markings then remember
-- whether they're on the bowl or the paper. Older versions of that mod (before 0.21.0) have no such list.
function RR.registerSeparable()
    if ItemPersonalization and ItemPersonalization.SEPARABLE_TYPES then
        ItemPersonalization.SEPARABLE_TYPES[RR.BOWL] = true
    end
end

-- Fires on the client, on the server, and in single player once every mod's Lua has loaded, so the mods' order doesn't
-- matter (Core.ResetLua, GameWindow.enter, GameServer.doMinimumInit, build 27379912).
Events.OnGameBoot.Add(RR.registerSeparable)

return RR
