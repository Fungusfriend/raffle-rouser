-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: the server's side. It owns every raffle; clients only ask.

    A client can send any command with any arguments, and can change the mod data of the items it holds. So:
    - The sender is the player object the game gives with the command. Account names in arguments are never read.
    - Whoever acts on a raffle must have its bowl: the item in their inventory whose ID and link code are the raffle's.
      A copy of the code on another bowl does nothing.
    - To view a raffle without having its bowl, the client sends the link code from the bowl's mod data. The game decides
      which items a player gets to see, so there's no check of where the bowl is. Viewing changes nothing.
    - What a client gets back is made by Raffle.publicView or Raffle.staffView.
    Selling, removing, and drawing happen at the end of timed actions, which the server times itself (see
    shared/TimedActions). The client asks first ("prepare"), so an action that can't work doesn't start.
]]

if isClient() then return end

require "RaffleRouser/Raffle"
require "RaffleRouser/Bowls"
require "RaffleRouser/Store"
local RR = RaffleRouser
local Raffle, Store, Bowls = RR.Raffle, RR.Store, RR.Bowls

RR.Server = RR.Server or {}
local Server = RR.Server

-- Helpers -----------------------------------------------------------------------------------

local function no(key, ...)
    return false, { "IGUI_RaffleRouser_" .. key, ... }
end

local function players()
    local list = {}
    if isServer() then
        local online = getOnlinePlayers()
        for i = 0, online:size() - 1 do list[#list + 1] = online:get(i) end
    else
        for i = 0, getNumActivePlayers() - 1 do list[#list + 1] = getSpecificPlayer(i) end
    end
    return list
end

local function send(player, command, args)
    if isServer() then
        sendServerCommand(player, RR.ID, command, args)
    else
        triggerEvent("OnServerCommand", RR.ID, command, args)
    end
end

-- No double quotes inside a value, so a name can't add fields of its own to a line.
local function quoted(value)
    return '"' .. RR.cleanText(tostring(value), 2000):gsub('"', "'") .. '"'
end

-- One line per change. The log is the only archive of a finished raffle. fields: a list of names and values.
local function log(player, action, raffle, fields)
    local parts = { "account=" .. (player and quoted(player:getUsername()) or "server"), "action=" .. action }
    if raffle then
        parts[#parts + 1] = "raffle=" .. raffle.id
        parts[#parts + 1] = "title=" .. quoted(raffle.title)
    end
    for i = 1, #(fields or {}), 2 do
        local value = fields[i + 1]
        parts[#parts + 1] = fields[i] .. "=" .. (type(value) == "number" and tostring(value) or quoted(value))
    end
    writeLog(RR.ID, table.concat(parts, " "))
end

local function changed(raffle, player)
    raffle.activity = getTimestamp()
    if player then raffle.account = player:getUsername() end
    Store.save()
end

-- Tells whoever has the bowl what to announce, and the least that the server forces. Their client says it in chat, and
-- the chat decides who hears it.
local function announce(raffle, holder, kind, args)
    args.kind, args.title, args.forced = kind, raffle.title, RR.option("ForcedAnnouncements")
    send(holder, "announce", args)
end

-- Whether there's any raffle, so staff are only offered the list if there is.
local function sendActive(player)
    send(player, "active", { active = #Store.all() > 0 })
end

local function sendActiveToAll()
    for _, player in ipairs(players()) do sendActive(player) end
end

local function runs(raffle, bowl)
    local data = RR.bowlData(bowl)
    return data ~= nil and raffle.bowl == bowl:getID() and raffle.id == data.raffle and raffle.code == data.code
end

-- The raffle this bowl has a claim to, by the server's own record.
function Server.raffleOn(bowl)
    return Store.byBowl(bowl:getID())
end

-- The raffle that the player runs with this bowl. Returns it and the bowl, or nil and the reason.
local function controlled(player, bowlId)
    local bowl = RR.findBowl(player, bowlId)
    if not bowl then
        local _, reason = no("NoBowl")
        return nil, reason
    end
    local raffle = Server.raffleOn(bowl)
    if raffle and runs(raffle, bowl) then return raffle, bowl end
    local data = RR.bowlData(bowl)
    if data and data.raffle then Bowls.clear(player, bowl) end -- its raffle was moved or canceled
    local _, reason = no("NoRaffle")
    return nil, reason
end

-- The online player who has the raffle's bowl, and the bowl.
local function holderOf(raffle)
    for _, player in ipairs(players()) do
        local bowl = RR.findBowl(player, raffle.bowl)
        if bowl and runs(raffle, bowl) then return player, bowl end
    end
    return nil
end

local function isRequestId(id)
    return type(id) == "string" and id ~= "" and #id <= RR.MAX_REQUEST_ID
end

-- Ends a raffle early. player: who did it, or nil for the server.
local function cancel(raffle, player, action)
    local holder, bowl = holderOf(raffle)
    local lost = #raffle.tickets
    Store.remove(raffle)
    Store.save()
    log(player, action, raffle, { "tickets", lost, "drawn", #raffle.drawn })
    if holder then
        Bowls.clear(holder, bowl)
        if holder == player then
            announce(raffle, holder, "canceled", {})
        else
            send(holder, "ended", { title = raffle.title }) -- not something that their character did
        end
    end
    if #Store.all() == 0 then sendActiveToAll() end
end

-- Timed actions -----------------------------------------------------------------------------

-- Everything that must be true to start an action, and again to finish it.
local function checkAction(player, args)
    if not isRequestId(args.request) then return no("BadRequest") end
    local raffle, bowl = controlled(player, args.bowl)
    if not raffle then return false, bowl end
    if Raffle.wasDone(raffle, args.request) then return no("AlreadyDone") end
    local ok, reason
    if args.action == "add" then
        local problem = RR.writingProblem(player)
        if problem then return false, { problem } end
        ok, reason = Raffle.canAdd(raffle, args.name, args.quantity)
    elseif args.action == "remove" then
        ok, reason = Raffle.canRemove(raffle, args.name, args.quantity)
    elseif args.action == "draw" then
        ok, reason = Raffle.canDraw(raffle, args.prize)
    else
        return no("BadRequest")
    end
    if not ok then return false, reason end
    return true, raffle, bowl
end

local function reject(player, command, args, reason)
    log(player, "rejected", nil, { "command", command, "reason", reason[1], "bowl", args.bowl or "none" })
    send(player, "result", { request = isRequestId(args.request) and args.request or nil, ok = false, reason = reason })
end

local function numbersText(numbers)
    local parts = {}
    for i, number in ipairs(numbers) do parts[i] = tostring(number) end
    return table.concat(parts, ",")
end

local finish = {}

function finish.add(player, args, raffle)
    local first, last, name = Raffle.add(raffle, args.name, args.quantity, args.request)
    changed(raffle, player)
    log(player, "add", raffle, { "name", name, "quantity", args.quantity, "first", first, "last", last })
    announce(raffle, player, "added", { name = name, quantity = args.quantity })
end

function finish.remove(player, args, raffle)
    local numbers = Raffle.remove(raffle, args.name, args.quantity, args.request)
    local name = RR.cleanText(args.name, RR.MAX_NAME)
    changed(raffle, player)
    log(player, "remove", raffle, { "name", name, "quantity", args.quantity, "tickets", numbersText(numbers) })
    announce(raffle, player, "removed", { name = name, quantity = args.quantity })
end

function finish.draw(player, args, raffle, bowl)
    local drawn = Raffle.draw(raffle, args.prize, args.request, function(n) return ZombRand(n) end)
    changed(raffle, player)
    log(player, "draw", raffle,
        { "ticket", drawn.number, "name", drawn.name, "prize", drawn.prize or "none", "left", #raffle.tickets })
    Bowls.updateState(player, bowl, raffle)
    Bowls.giveTicket(player, raffle, drawn)
    announce(raffle, player, "drawn", { name = drawn.name, number = drawn.number, prize = drawn.prize })
end

-- The end of a timed action. args: action, bowl, request, and name and quantity, or prize. Returns whether it was
-- done.
function Server.finishAction(player, args)
    local ok, raffle, bowl = checkAction(player, args)
    if not ok then
        reject(player, args.action, args, raffle)
        return false
    end
    finish[args.action](player, args, raffle, bowl)
    return true
end

-- Recipe ------------------------------------------------------------------------------------

-- The recipe is about to take this bowl away. OnTest refuses a bowl with a raffle. Should one get here anyway, the
-- raffle goes on in a new Raffle Bowl.
function Server.recycle(player, bowl)
    local raffle = Server.raffleOn(bowl)
    if not raffle then
        Bowls.giveOriginal(player, bowl)
        return
    end
    local replacement = instanceItem(RR.BOWL)
    local data = RR.bowlData(bowl)
    replacement:getModData()[RR.ID] = { raffle = false, code = false, original = data and data.original }
    Bowls.copyMarkings(bowl, replacement)
    Bowls.give(player, replacement, true)
    raffle.bowl, raffle.code = replacement:getID(), RR.newId()
    Store.save()
    Bowls.link(player, replacement, raffle)
end

-- Commands ----------------------------------------------------------------------------------
-- Each returns true, or false and the reason. The client is told which.

local commands = {}

function commands.hello(player)
    sendActive(player)
    return true
end

function commands.prepare(player, args)
    local ok, reason = checkAction(player, args)
    if not ok then return false, reason end
    return true
end

function commands.start(player, args)
    local bowl = RR.findBowl(player, args.bowl)
    if not bowl then return no("NoBowl") end
    if not RR.mayStart(player) then return no("MayNotStart") end
    if Server.raffleOn(bowl) then return no("BowlInUse") end
    local ok, reason = Raffle.checkNew(args.title, args.cap)
    if not ok then return false, reason end
    local raffle = Raffle.new(Store.takeId(), RR.newId(), bowl:getID(), args.title, args.cap, args.prizes,
        getTimestamp())
    Store.add(raffle)
    changed(raffle, player)
    log(player, "start", raffle, { "bowl", raffle.bowl, "cap", raffle.cap, "prizes", #raffle.prizes })
    Bowls.link(player, bowl, raffle)
    if #Store.all() == 1 then sendActiveToAll() end
    return true
end

-- The answer carries the request's ID, so the client knows which of its split screen players asked.
local function sendView(player, args, raffle, purpose)
    send(player, "view",
        { request = args.request, view = Raffle.publicView(raffle), bowl = args.bowl, purpose = purpose })
end

-- Commands on a raffle whose bowl the player has: run(player, args, raffle, bowl).
local function holderCommand(run)
    return function(player, args)
        local raffle, bowl = controlled(player, args.bowl)
        if not raffle then return false, bowl end
        return run(player, args, raffle, bowl)
    end
end

commands.edit = holderCommand(function(player, args, raffle)
    local ok, reason = Raffle.canEdit(raffle, args.cap)
    if not ok then return false, reason end
    raffle.cap = args.cap
    Raffle.setPrizes(raffle, args.prizes)
    changed(raffle, player)
    local texts = {}
    for i, prize in ipairs(raffle.prizes) do texts[i] = prize.text end
    log(player, "edit", raffle, { "cap", raffle.cap, "prizes", table.concat(texts, "; ") })
    return true
end)

commands.award = holderCommand(function(player, args, raffle)
    local ok, reason = Raffle.canAward(raffle, args.prize, args.ticket)
    if not ok then return false, reason end
    local ticket = Raffle.award(raffle, args.prize, args.ticket)
    changed(raffle, player)
    log(player, "award", raffle, { "prize", raffle.prizes[args.prize].text, "ticket", args.ticket,
        "name", ticket and ticket.name or "none" })
    sendView(player, args, raffle, "award")
    return true
end)

commands.close = holderCommand(function(player, args, raffle, bowl)
    local ok, reason = Raffle.canClose(raffle)
    if not ok then return false, reason end
    raffle.state = Raffle.CLOSED
    changed(raffle, player)
    log(player, "close", raffle, { "tickets", #raffle.tickets })
    Bowls.updateState(player, bowl, raffle)
    announce(raffle, player, "closed", { total = #raffle.tickets })
    return true
end)

commands.reopen = holderCommand(function(player, args, raffle, bowl)
    local ok, reason = Raffle.canReopen(raffle)
    if not ok then return false, reason end
    raffle.state = Raffle.OPEN
    changed(raffle, player)
    log(player, "reopen", raffle, { "tickets", #raffle.tickets })
    Bowls.updateState(player, bowl, raffle)
    return true
end)

commands.finish = holderCommand(function(player, args, raffle, bowl)
    local ok, reason = Raffle.canFinish(raffle)
    if not ok then return false, reason end
    Store.remove(raffle)
    Store.save()
    for _, prize in ipairs(raffle.prizes) do
        log(player, "archive", raffle, { "prize", prize.text, "ticket", prize.ticket or "none" })
    end
    for _, ticket in ipairs(raffle.drawn) do
        log(player, "archive", raffle, { "drawn", ticket.number, "name", ticket.name, "prize", ticket.prize or "none" })
    end
    for _, entry in ipairs(Raffle.entries(raffle)) do
        log(player, "archive", raffle, { "undrawn", entry.count, "name", entry.name })
    end
    log(player, "finish", raffle, { "drawn", #raffle.drawn, "undrawn", #raffle.tickets })
    Bowls.turnBack(player, bowl)
    if #Store.all() == 0 then sendActiveToAll() end
    return true
end)

commands.cancel = holderCommand(function(player, args, raffle)
    local ok, reason = Raffle.canCancel(raffle)
    if not ok then return false, reason end
    cancel(raffle, player, "cancel")
    return true
end)

-- Viewing -----------------------------------------------------------------------------------

-- args: bowl, for one that the player carries; bowl and code, its link code, for one that they see elsewhere; or raffle,
-- an ID from the staff's list. purpose: what the client wants it for. It gets that back.
function commands.view(player, args)
    local raffle, reason
    if args.raffle then
        if not RR.isStaff(player) then return no("NotStaff") end
        raffle = Store.find(args.raffle)
        if not raffle then return no("NoRaffle") end
    elseif RR.findBowl(player, args.bowl) then
        raffle, reason = controlled(player, args.bowl)
        if not raffle then return false, reason end
    else
        raffle = Store.byBowl(args.bowl)
        if not raffle or raffle.code ~= args.code then return no("NoRaffle") end
    end
    sendView(player, args, raffle, args.purpose)
    return true
end

-- Staff -------------------------------------------------------------------------------------

local function sendStaffList(player, args)
    local list = {}
    for i, raffle in ipairs(Store.all()) do list[i] = Raffle.staffView(raffle) end
    send(player, "staffList", { request = args.request, raffles = list })
end

local function staffCommand(run)
    return function(player, args)
        if not RR.isStaff(player) then return no("NotStaff") end
        return run(player, args)
    end
end

commands.staffList = staffCommand(function(player, args)
    sendStaffList(player, args)
    return true
end)

commands.staffCancel = staffCommand(function(player, args)
    local raffle = Store.find(args.raffle)
    if not raffle then return no("NoRaffle") end
    cancel(raffle, player, "staffCancel")
    sendStaffList(player, args)
    return true
end)

commands.staffMove = staffCommand(function(player, args)
    local raffle = Store.find(args.raffle)
    if not raffle then return no("NoRaffle") end
    local bowl = RR.findBowl(player, args.bowl)
    if not bowl then return no("NoBowl") end
    if Server.raffleOn(bowl) then return no("BowlInUse") end
    local oldHolder, oldBowl = holderOf(raffle)
    raffle.bowl, raffle.code = bowl:getID(), RR.newId()
    changed(raffle, player)
    log(player, "staffMove", raffle, { "bowl", raffle.bowl })
    if oldHolder then Bowls.clear(oldHolder, oldBowl) end
    Bowls.link(player, bowl, raffle)
    sendStaffList(player, args)
    return true
end)

-- Events ------------------------------------------------------------------------------------

function Server.onClientCommand(module, command, player, args)
    if module ~= RR.ID or not commands[command] or not player then return end
    if type(args) ~= "table" then args = {} end
    local ok, reason = commands[command](player, args)
    if not ok then
        reject(player, command, args, reason)
    elseif isRequestId(args.request) then
        send(player, "result", { request = args.request, ok = true })
    end
end

-- Cancels raffles that nobody touched for days, and clears bowls whose raffle was moved or canceled while their holder
-- was away. Runs every ten minutes of game time.
function Server.sweep()
    local now, stale = getTimestamp(), {}
    for _, raffle in ipairs(Store.all()) do
        if Raffle.isStale(raffle, now) then stale[#stale + 1] = raffle end
    end
    for _, raffle in ipairs(stale) do cancel(raffle, nil, "expire") end
    for _, player in ipairs(players()) do
        local bowls = player:getInventory():getAllTypeRecurse(RR.BOWL)
        for i = 0, bowls:size() - 1 do
            local bowl = bowls:get(i)
            local data, raffle = RR.bowlData(bowl), Server.raffleOn(bowl)
            if raffle and runs(raffle, bowl) then
                Bowls.updateState(player, bowl, raffle)
            elseif data and data.raffle then
                Bowls.clear(player, bowl)
            end
        end
    end
end

Events.OnClientCommand.Add(Server.onClientCommand)
Events.EveryTenMinutes.Add(Server.sweep)

return Server
