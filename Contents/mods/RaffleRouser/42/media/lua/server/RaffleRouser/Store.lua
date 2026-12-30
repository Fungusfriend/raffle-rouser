-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: the server's raffles, kept in a file.

    Not in global mod data: any client can ask for a copy of any table there (GlobalModData.receiveRequest, build
    27379912), which would give away the accounts. Global mod data only holds a random ID of the world, so a wiped
    server doesn't take over the raffles of the world before it.

    The file is written after every change, in turns to two files with a rising sequence number. If the server stops
    in the middle of a write, the other file is still whole, and at most the last change is lost.
]]

if isClient() then return end

require "RaffleRouser/Codec"
local RR = RaffleRouser

RR.Store = RR.Store or {}
local Store = RR.Store

local SLOTS = { "a", "b" }

local state = { world = "", sequence = 0, nextId = 1, raffles = {} }
local fileName, nextSlot = nil, 1

-- One pair of files per server name (or save, in single player), since servers can share a profile folder.
local function baseName()
    local name = isServer() and getServerName() or getWorld():getWorld()
    return "raffles_" .. name:gsub("[^%w%-]", function(c) return "_" .. c:byte() end)
end

local function slotName(slot)
    return fileName .. "_" .. SLOTS[slot] .. ".txt"
end

local function read(slot)
    local reader = getModStorage():reader(slotName(slot))
    if not reader then return nil end
    local lines = {}
    local line = reader:readLine()
    while line do
        lines[#lines + 1] = line
        line = reader:readLine()
    end
    reader:close()
    local saved, problem = RR.Codec.decode(lines)
    if not saved then print("[RaffleRouser] Can't read " .. slotName(slot) .. ": " .. tostring(problem)) end
    return saved
end

function Store.save()
    state.sequence = state.sequence + 1
    local writer = getModStorage():writer(slotName(nextSlot))
    if not writer then
        print("[RaffleRouser] Can't write " .. slotName(nextSlot))
        return
    end
    for _, line in ipairs(RR.Codec.encode(state)) do writer:writeln(line) end
    writer:close()
    nextSlot = 3 - nextSlot
end

-- isNewGame: the world was just made, so any raffles in the files are from another one.
function Store.load(isNewGame)
    fileName = baseName()
    local modData = ModData.getOrCreate(RR.ID)
    local newest, newestSlot, sequence = nil, 2, 0
    for slot = 1, #SLOTS do
        local saved = read(slot)
        if saved then
            sequence = math.max(sequence, saved.sequence)
            -- A world without an ID can be an old one that crashed before it was first saved with the mod.
            local isOurs = saved.world == modData.world or (not modData.world and not isNewGame)
            if isOurs and (not newest or saved.sequence > newest.sequence) then newest, newestSlot = saved, slot end
        end
    end
    state = newest or { nextId = 1, raffles = {} }
    state.sequence = sequence -- also past another world's, so ours is the newest from the first save on
    state.world = modData.world or state.world or RR.newId()
    modData.world = state.world
    nextSlot = 3 - newestSlot
end

function Store.all()
    return state.raffles
end

function Store.find(id)
    for _, raffle in ipairs(state.raffles) do
        if raffle.id == id then return raffle end
    end
    return nil
end

function Store.byBowl(bowlId)
    for _, raffle in ipairs(state.raffles) do
        if raffle.bowl == bowlId then return raffle end
    end
    return nil
end

function Store.takeId()
    local id = "R" .. state.nextId
    state.nextId = state.nextId + 1
    return id
end

function Store.add(raffle)
    state.raffles[#state.raffles + 1] = raffle
end

function Store.remove(raffle)
    for i, other in ipairs(state.raffles) do
        if other == raffle then
            table.remove(state.raffles, i)
            return
        end
    end
end

Events.OnInitGlobalModData.Add(Store.load)

return Store
