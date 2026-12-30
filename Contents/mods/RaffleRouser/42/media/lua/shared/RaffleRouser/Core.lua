-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: constants, sandbox options, names, and the checks that the client and the server share.
]]

RaffleRouser = RaffleRouser or {}
local RR = RaffleRouser

RR.ID = "RaffleRouser" -- also the command module, the bowl's mod data key, and the log's name
RR.BOWL = "RaffleRouser.RaffleBowl"
RR.TICKET = "RaffleRouser.RaffleWinner"
RR.DEFAULT_ORIGINAL = "Base.Bowl"

RR.MAX_NAME = 40        -- ticket names
RR.MAX_TITLE = 30       -- raffle names
RR.MAX_PRIZE = 60
RR.MAX_PRIZES = 30
RR.MAX_REQUEST_ID = 64

-- Who can start a raffle (WhoCanStart)
RR.START_ANYONE, RR.START_APPROVED, RR.START_STAFF = 1, 2, 3
-- How much a manager's character announces: nothing, what they do without names, or everything. The server's level
-- (ForcedAnnouncements) is the least, and the player can pick a higher one in their mod options.
RR.ANNOUNCE_NONE, RR.ANNOUNCE_GENERIC, RR.ANNOUNCE_FULL = 1, 2, 3

-- Sandbox options ---------------------------------------------------------------------------
-- The same defaults and limits as in sandbox-options.txt (a test compares them).
RR.DEFAULTS = {
    WhoCanStart = 1,
    ApprovedAccounts = "",
    MaxEntryCap = 20,
    MaxTickets = 500,
    TicketSeconds = 0.5,
    DrawSeconds = 3,
    InactiveDays = 7,
    ForcedAnnouncements = 1,
}
RR.LIMITS = {
    WhoCanStart = { 1, 3 },
    MaxEntryCap = { 1, 100 },
    MaxTickets = { 10, 2000 },
    TicketSeconds = { 0, 5 },
    DrawSeconds = { 0, 10 },
    InactiveDays = { 1, 60 },
    ForcedAnnouncements = { 1, 3 },
}

function RR.option(name)
    local default, limits = RR.DEFAULTS[name], RR.LIMITS[name]
    local value = SandboxVars and SandboxVars[RR.ID] and SandboxVars[RR.ID][name]
    if not limits then return type(value) == "string" and value or default end
    value = tonumber(value)
    if not value then return default end
    return math.max(limits[1], math.min(limits[2], value))
end

-- Text --------------------------------------------------------------------------------------

-- Trims text, joins runs of spaces, and takes out line breaks and what the game's chat and halo texts read as
-- formatting: <RGB:1,0,0>, [col=255,0,0], *red*.
function RR.cleanText(text, maxLength)
    if type(text) ~= "string" then return "" end
    text = text:gsub("<%u+[^<>]*>", " "):gsub("%[%a+=[^%[%]]*%]", " ")
    text = text:gsub("[<>%[%]%*]", ""):gsub("%c", " "):gsub("%s+", " ")
    text = text:gsub("^ ", ""):sub(1, maxLength):gsub(" $", "")
    return text
end

-- What a ticket name is matched by: capitalization and extra spaces don't count.
function RR.nameKey(name)
    return RR.cleanText(name, RR.MAX_NAME):lower()
end

-- lines: one prize per line, or a list of prizes. Returns the clean list, without empty ones.
function RR.cleanPrizes(lines)
    local list, prizes = {}, {}
    if type(lines) == "string" then
        for line in (lines .. "\n"):gmatch("([^\r\n]*)[\r\n]") do list[#list + 1] = line end
    elseif type(lines) == "table" then
        for i = 1, #lines do list[i] = lines[i] end
    end
    for _, line in ipairs(list) do
        local prize = RR.cleanText(line, RR.MAX_PRIZE)
        if prize ~= "" and #prizes < RR.MAX_PRIZES then prizes[#prizes + 1] = prize end
    end
    return prizes
end

-- Whether value is a whole number of at least min. Not true for NaN and infinity, which a client can send.
function RR.isWhole(value, min)
    return type(value) == "number" and value == math.floor(value) and value >= min and value < 1e9
end

-- Whether username is in a list of accounts separated by semicolons. Accounts are matched exactly.
function RR.isInList(username, list)
    if not username or username == "" then return false end
    for account in (list .. ";"):gmatch("([^;]*);") do
        if account:gsub("^%s+", ""):gsub("%s+$", "") == username then return true end
    end
    return false
end

-- Items -------------------------------------------------------------------------------------

function RR.isBowl(item)
    return item ~= nil and item:getFullType() == RR.BOWL
end

--[[
    What a Raffle Bowl stores, under one key of its mod data:
      raffle, code   the raffle's ID and link code, or false
      title, state   the raffle's name and "open", "closed", or "drawn" (closed, with a draw), for the menu
      original       the bowl it was made from: type, name (false if it had no custom name), and data, a copy of its
                     mod data
    A client can change the mod data of an item it holds, so the server trusts none of it: see Server.lua.
]]
function RR.bowlData(item)
    local data = item:getModData()[RR.ID]
    return type(data) == "table" and data or nil
end

function RR.findBowl(player, id)
    if type(id) ~= "number" then return nil end
    local item = player:getInventory():getItemWithIDRecursiv(id)
    return RR.isBowl(item) and item or nil
end

-- An item that a Raffle Bowl can be made from, as far as its type goes: any bowl by the game's tag, also from other mods.
-- Not food, in case a mod tags a bowl with something in it.
function RR.isPlainBowl(item)
    return item:hasTag(ItemTag.BOWL) and not item:isFood()
end

-- Whether fullType is a bowl by the same tag. False if no loaded mod has such an item.
function RR.isPlainBowlType(fullType)
    local script = type(fullType) == "string" and getScriptManager():getItem(fullType) or nil
    return script ~= nil and script:hasTag(ItemTag.BOWL)
end

-- Checks ------------------------------------------------------------------------------------

-- Staff can add items to players on a server (GM and up by default). Without a server, the player is their own
-- staff.
function RR.isStaff(player)
    if not isServer() and not isClient() then return true end
    local role = player:getRole()
    return role ~= nil and role:hasCapability(Capability.AddItem)
end

function RR.mayStart(player)
    local who = RR.option("WhoCanStart")
    if who == RR.START_ANYONE or RR.isStaff(player) then return true end
    return who == RR.START_APPROVED and RR.isInList(player:getUsername(), RR.option("ApprovedAccounts"))
end

-- What vanilla takes to write on literature: an item with the write tag, or a pen or pencil by its older tags.
local function writingTags()
    return { ItemTag.WRITE, ItemTag.PEN, ItemTag.PENCIL, ItemTag.BLUE_PEN, ItemTag.RED_PEN, ItemTag.GREEN_PEN }
end

-- Why the player can't write, as a translation key, or nil. The game only knows the light around players of this
-- machine (IsoPlayer.tooDarkToRead is always false on a server, build 27379912), so light is checked by the client.
function RR.writingProblem(player)
    local inventory, hasTool = player:getInventory(), false
    for _, tag in ipairs(writingTags()) do
        hasTool = hasTool or inventory:containsTagRecurse(tag)
    end
    if not hasTool then return "IGUI_RaffleRouser_NoWritingTool" end
    if player:hasTrait(CharacterTrait.ILLITERATE) then return "ContextMenu_Illiterate" end
    if player:tooDarkToRead() then return "ContextMenu_TooDark" end
    return nil
end

function RR.newId()
    return getRandomUUID()
end

return RR
