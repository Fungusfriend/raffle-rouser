-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: changes to items, on the server (or in single player).

    syncItemFields sends a name only while the item has a custom one, and mod data only if there is some
    (SyncItemFieldsPacket, build 27379912). So a default name is sent as a custom one first, and cleared fields are
    false, not nil.
]]

if isClient() then return end

require "RaffleRouser/Raffle"
local RR = RaffleRouser

RR.Bowls = RR.Bowls or {}
local Bowls = RR.Bowls

local MAX_DEPTH = 10

-- Where the Item Personalization mod keeps an item's markings (etchings, paintings): a list.
local MARKINGS_KEY = "condition:ItemPersonalization_Marks"

local function sync(player, item)
    if isServer() then syncItemFields(player, item) end
end

-- Copies what the game can save in mod data: text, numbers, booleans, and tables of them.
local function copyInto(target, source, depth)
    for key, value in pairs(source) do
        if type(value) == "table" then
            if depth < MAX_DEPTH then target[key] = copyInto({}, value, depth + 1) end
        elseif type(value) == "string" or type(value) == "number" or type(value) == "boolean" then
            target[key] = value
        end
    end
    return target
end

-- Gives target the markings that source has now, in place of its own. A list that's empty counts: they were removed.
-- Without a list, source never had any, or got none when it was made, so target keeps its own.
-- This copies the part each marking is on, too, so it's for making another Raffle Bowl.
function Bowls.copyMarkings(source, target)
    local markings = source:getModData()[MARKINGS_KEY]
    if type(markings) == "table" then target:getModData()[MARKINGS_KEY] = copyInto({}, markings, 1) end
end

-- Gives the original bowl its own markings back from the Raffle Bowl, and those made on the whole Raffle Bowl, but not
-- the paper's. Item Personalization knows which is which (since its version 0.21.0; see RR.registerSeparable). Without
-- it, or without a list, it's the same as copyMarkings.
local function giveBackMarkings(bowl, item)
    if ItemPersonalization and ItemPersonalization.giveBackMarks and type(bowl:getModData()[MARKINGS_KEY]) == "table" then
        ItemPersonalization.giveBackMarks(bowl, item)
    else
        Bowls.copyMarkings(bowl, item)
    end
end

local function defaultName(item)
    return item:getScriptItem():getDisplayName()
end

local function dataOf(bowl)
    local modData = bowl:getModData()
    if type(modData[RR.ID]) ~= "table" then modData[RR.ID] = { raffle = false, code = false } end
    return modData[RR.ID]
end

-- Puts an item in the player's inventory, or on the ground if it's too much to carry. mustFit: it takes the place of
-- one that's about to go, so it always fits.
function Bowls.give(player, item, mustFit)
    local inventory = player:getInventory()
    inventory:AddItem(item)
    if not mustFit and inventory:getCapacityWeight() > inventory:getEffectiveCapacity(player) then
        inventory:Remove(item)
        local x, y, z = player:getX(), player:getY(), player:getZ()
        player:getCurrentSquare():AddWorldInventoryItem(item, x - math.floor(x), y - math.floor(y), z - math.floor(z))
    elseif isServer() then
        sendAddItemToContainer(inventory, item)
    end
end

local function take(player, item)
    local container = item:getContainer()
    player:removeFromHands(item)
    container:Remove(item)
    if isServer() then sendRemoveItemFromContainer(container, item) end
end

-- The original bowl -------------------------------------------------------------------------

function Bowls.recordOriginal(player, bowl, source)
    dataOf(bowl).original = {
        type = source:getFullType(),
        name = source:isCustomName() and source:getDisplayName() or false,
        condition = source:getCondition(), -- else, making a Raffle Bowl would repair a bowl that can wear out
        data = copyInto({}, source:getModData(), 1),
    }
    sync(player, bowl)
end

-- A new item that is the bowl this one was made from, with the markings that this one has now, except the paper's.
-- A client can write anything to the mod data of a bowl it holds, so only a type that's a bowl counts. Without one, such
-- as when its mod was removed, it's a plain bowl.
local function makeOriginal(bowl)
    local data = RR.bowlData(bowl)
    local original = data and data.original
    if type(original) ~= "table" or not RR.isPlainBowlType(original.type) then
        original = { type = RR.DEFAULT_ORIGINAL }
    end
    local item = instanceItem(original.type)
    if RR.isWhole(original.condition, 0) then item:setConditionNoSound(original.condition) end -- at most its maximum
    if type(original.data) == "table" then copyInto(item:getModData(), original.data, 1) end
    giveBackMarkings(bowl, item)
    if type(original.name) == "string" then
        item:setName(original.name)
        item:setCustomName(true)
    end
    return item
end

-- For the recipe, which takes the Raffle Bowl away itself.
function Bowls.giveOriginal(player, bowl)
    Bowls.give(player, makeOriginal(bowl), true)
end

-- For finishing a raffle.
function Bowls.turnBack(player, bowl)
    local original = makeOriginal(bowl)
    take(player, bowl)
    Bowls.give(player, original, true)
end

-- Raffles on bowls --------------------------------------------------------------------------

-- Makes the bowl the one that runs the raffle. The raffle's own code and bowl say the same.
function Bowls.link(player, bowl, raffle)
    local data = dataOf(bowl)
    data.raffle, data.code = raffle.id, raffle.code
    data.title, data.state = raffle.title, RR.Raffle.menuState(raffle)
    bowl:setName(getText("IGUI_RaffleRouser_ItemName", defaultName(bowl), raffle.title))
    bowl:setCustomName(true)
    sync(player, bowl)
end

-- Keeps the state that the menu goes by current.
function Bowls.updateState(player, bowl, raffle)
    local data, state = dataOf(bowl), RR.Raffle.menuState(raffle)
    if data.state == state then return end
    data.state = state
    sync(player, bowl)
end

-- Makes it an unused Raffle Bowl. It keeps its record of the original bowl.
function Bowls.clear(player, bowl)
    local data = dataOf(bowl)
    data.raffle, data.code, data.title, data.state = false, false, false, false
    bowl:setName(defaultName(bowl))
    bowl:setCustomName(true)
    sync(player, bowl)
    bowl:setCustomName(false)
    sync(player, bowl)
end

-- Tickets -----------------------------------------------------------------------------------

function Bowls.giveTicket(player, raffle, drawn)
    local ticket = instanceItem(RR.TICKET)
    ticket:setName(getText("IGUI_RaffleRouser_ItemName", defaultName(ticket), drawn.name))
    ticket:setCustomName(true)
    local lines = { getText("IGUI_RaffleRouser_TicketRaffle", raffle.title),
        getText("IGUI_RaffleRouser_TicketNumber", drawn.number),
        getText("IGUI_RaffleRouser_TicketWinner", drawn.name) } -- also here, since players can rename items
    if drawn.prize then lines[#lines + 1] = getText("IGUI_RaffleRouser_TicketPrize", drawn.prize) end
    -- The game formats a tooltip like any other text, so a percent sign has to be doubled.
    ticket:setTooltip((table.concat(lines, "\n"):gsub("%%", "%%%%")))
    Bowls.give(player, ticket)
end

return Bowls
