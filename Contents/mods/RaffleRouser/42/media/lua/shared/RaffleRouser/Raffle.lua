-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: the rules of one raffle. No game API here, so the offline tests cover all of it.

    A raffle:
      id, title     its ID (for the log and staff) and name
      state         OPEN or CLOSED. A finished or canceled raffle is dropped: the log is its archive.
      code, bowl    the link code and item ID of the bowl that runs it
      account       the last account to act on it. Never sent to a client that isn't staff.
      cap           the most tickets for one name
      prizes        list of { text, ticket }. ticket is the number of the drawn ticket it went to, or nil.
      nextNumber    the next ticket's number
      activity      when it last changed, in seconds
      tickets       the tickets left in the bowl, in the order they were sold: list of { number, name }
      drawn         list of { number, name, prize }. prize is nil if none was named.
      requests      the IDs of the last requests that changed tickets, so none is done twice

    The functions that can refuse return true, or false and the reason: a translation key and its arguments.
]]

require "RaffleRouser/Core"
local RR = RaffleRouser

RR.Raffle = RR.Raffle or {}
local Raffle = RR.Raffle

Raffle.OPEN, Raffle.CLOSED = "open", "closed"
local MAX_REQUESTS = 50

local function no(key, ...)
    return false, { "IGUI_RaffleRouser_" .. key, ... }
end

-- New raffles -------------------------------------------------------------------------------

-- cap: what the manager typed. Returns true, or false and the reason.
function Raffle.checkCap(cap)
    local max = RR.option("MaxEntryCap")
    if not RR.isWhole(cap, 1) or cap > max then return no("BadCap", max) end
    return true
end

function Raffle.checkNew(title, cap)
    if RR.cleanText(title, RR.MAX_TITLE) == "" then return no("NoTitle") end
    return Raffle.checkCap(cap)
end

function Raffle.new(id, code, bowl, title, cap, prizes, now)
    local raffle = {
        id = id, code = code, bowl = bowl, title = RR.cleanText(title, RR.MAX_TITLE), state = Raffle.OPEN, cap = cap,
        account = "", prizes = {}, nextNumber = 1, activity = now, tickets = {}, drawn = {}, requests = {},
    }
    Raffle.setPrizes(raffle, prizes)
    return raffle
end

-- Facts -------------------------------------------------------------------------------------

function Raffle.hasSold(raffle)
    return raffle.nextNumber > 1
end

function Raffle.hasDrawn(raffle)
    return #raffle.drawn > 0
end

-- "open", "closed", or "drawn": what the menu needs to know.
function Raffle.menuState(raffle)
    return Raffle.hasDrawn(raffle) and "drawn" or raffle.state
end

-- The tickets with this name, drawn ones too: the cap is for the whole raffle.
function Raffle.countFor(raffle, name)
    local key, count = RR.nameKey(name), 0
    for _, list in ipairs({ raffle.tickets, raffle.drawn }) do
        for _, ticket in ipairs(list) do
            if RR.nameKey(ticket.name) == key then count = count + 1 end
        end
    end
    return count
end

-- The names in the bowl with their counts, in the order of their first ticket.
function Raffle.entries(raffle)
    local entries, byKey = {}, {}
    for _, ticket in ipairs(raffle.tickets) do
        local key = RR.nameKey(ticket.name)
        if not byKey[key] then
            byKey[key] = { name = ticket.name, count = 0 }
            entries[#entries + 1] = byKey[key]
        end
        byKey[key].count = byKey[key].count + 1
    end
    return entries
end

function Raffle.wasDone(raffle, request)
    for _, id in ipairs(raffle.requests) do
        if id == request then return true end
    end
    return false
end

local function remember(raffle, request)
    raffle.requests[#raffle.requests + 1] = request
    while #raffle.requests > MAX_REQUESTS do table.remove(raffle.requests, 1) end
end

-- Tickets -----------------------------------------------------------------------------------

local function checkNameAndQuantity(name, quantity)
    if RR.cleanText(name, RR.MAX_NAME) == "" then return no("NoName") end
    if not RR.isWhole(quantity, 1) then return no("BadQuantity") end
    return true
end

function Raffle.canAdd(raffle, name, quantity)
    if raffle.state ~= Raffle.OPEN then return no("NotOpen") end
    local ok, reason = checkNameAndQuantity(name, quantity)
    if not ok then return ok, reason end
    local left = raffle.cap - Raffle.countFor(raffle, name)
    if quantity > left then return no("OverCap", RR.cleanText(name, RR.MAX_NAME), math.max(0, left)) end
    left = RR.option("MaxTickets") - #raffle.tickets
    if quantity > left then return no("OverTotal", math.max(0, left)) end
    return true
end

-- Adds the tickets. Returns the first and last number. A name keeps the spelling of its first ticket.
function Raffle.add(raffle, name, quantity, request)
    name = RR.cleanText(name, RR.MAX_NAME)
    local key = RR.nameKey(name)
    for _, ticket in ipairs(raffle.tickets) do
        if RR.nameKey(ticket.name) == key then
            name = ticket.name
            break
        end
    end
    local first = raffle.nextNumber
    for number = first, first + quantity - 1 do
        raffle.tickets[#raffle.tickets + 1] = { number = number, name = name }
    end
    raffle.nextNumber = first + quantity
    remember(raffle, request)
    return first, raffle.nextNumber - 1, name
end

function Raffle.canRemove(raffle, name, quantity)
    if raffle.state ~= Raffle.OPEN then return no("NotOpen") end
    local ok, reason = checkNameAndQuantity(name, quantity)
    if not ok then return ok, reason end
    local count = Raffle.countFor(raffle, name) -- none is drawn while the raffle is open
    if quantity > count then return no("TooFew", RR.cleanText(name, RR.MAX_NAME), count) end
    return true
end

-- Takes the name's newest tickets out. Their numbers aren't used again. Returns the numbers, lowest first.
function Raffle.remove(raffle, name, quantity, request)
    local key, numbers = RR.nameKey(name), {}
    for i = #raffle.tickets, 1, -1 do
        if #numbers == quantity then break end
        if RR.nameKey(raffle.tickets[i].name) == key then
            table.insert(numbers, 1, table.remove(raffle.tickets, i).number)
        end
    end
    remember(raffle, request)
    return numbers
end

-- Closing and drawing -----------------------------------------------------------------------

function Raffle.canClose(raffle)
    if raffle.state ~= Raffle.OPEN then return no("NotOpen") end
    return true
end

function Raffle.canReopen(raffle)
    if raffle.state ~= Raffle.CLOSED then return no("NotClosed") end
    if Raffle.hasDrawn(raffle) then return no("AlreadyDrawn") end
    return true
end

function Raffle.canFinish(raffle)
    if raffle.state ~= Raffle.CLOSED then return no("NotClosed") end
    return true
end

-- The holder's cancel. Staff can cancel any raffle.
function Raffle.canCancel(raffle)
    if Raffle.hasDrawn(raffle) then return no("CancelDrawn") end
    if raffle.state ~= Raffle.OPEN then return no("CancelClosed") end
    return true
end

-- prize: the number of the prize to draw for, or 0 for none.
function Raffle.canDraw(raffle, prize)
    if raffle.state ~= Raffle.CLOSED then return no("NotClosed") end
    if #raffle.tickets == 0 then return no("NoTickets") end
    if not RR.isWhole(prize, 0) or (prize > 0 and not raffle.prizes[prize]) then return no("NoSuchPrize") end
    return true
end

-- Takes one ticket out at random. random(n) returns a whole number from 0 to n - 1, each equally often.
function Raffle.draw(raffle, prize, request, random)
    local ticket = table.remove(raffle.tickets, random(#raffle.tickets) + 1)
    local drawn = { number = ticket.number, name = ticket.name }
    raffle.drawn[#raffle.drawn + 1] = drawn
    if raffle.prizes[prize] then
        drawn.prize = raffle.prizes[prize].text
        raffle.prizes[prize].ticket = ticket.number -- a second draw for a prize passes it on
    end
    remember(raffle, request)
    return drawn
end

-- Prizes ------------------------------------------------------------------------------------

function Raffle.canEdit(raffle, cap)
    if raffle.state ~= Raffle.OPEN then return no("NotOpen") end
    if cap == raffle.cap then return true end
    if Raffle.hasSold(raffle) then return no("CapLocked") end
    return Raffle.checkCap(cap)
end

function Raffle.setPrizes(raffle, prizes)
    raffle.prizes = {}
    for i, text in ipairs(RR.cleanPrizes(prizes)) do raffle.prizes[i] = { text = text } end
end

local function drawnTicket(raffle, number)
    for _, ticket in ipairs(raffle.drawn) do
        if ticket.number == number then return ticket end
    end
    return nil
end

-- number: the drawn ticket the prize went to, or 0 to take the mark off.
function Raffle.canAward(raffle, prize, number)
    if not Raffle.hasDrawn(raffle) then return no("NotDrawn") end
    if not RR.isWhole(prize, 1) or not raffle.prizes[prize] then return no("NoSuchPrize") end
    if number ~= 0 and not drawnTicket(raffle, number) then return no("NoSuchTicket") end
    return true
end

function Raffle.award(raffle, prize, number)
    raffle.prizes[prize].ticket = number ~= 0 and number or nil
    return drawnTicket(raffle, number)
end

-- What clients get --------------------------------------------------------------------------

-- Everything a player may see. The account, link code, and bowl aren't in it.
function Raffle.publicView(raffle)
    local view = {
        id = raffle.id, title = raffle.title, state = Raffle.menuState(raffle), cap = raffle.cap,
        total = #raffle.tickets, sold = Raffle.hasSold(raffle), entries = Raffle.entries(raffle), prizes = {},
        drawn = {}, room = math.max(0, RR.option("MaxTickets") - #raffle.tickets),
    }
    for i, prize in ipairs(raffle.prizes) do view.prizes[i] = { text = prize.text, ticket = prize.ticket } end
    for i, ticket in ipairs(raffle.drawn) do
        view.drawn[i] = { number = ticket.number, name = ticket.name, prize = ticket.prize }
    end
    return view
end

-- For the staff's list.
function Raffle.staffView(raffle)
    return {
        id = raffle.id, title = raffle.title, state = Raffle.menuState(raffle), account = raffle.account,
        total = #raffle.tickets,
    }
end

-- How many tickets a name has in a public view, and how many more it can have.
function Raffle.roomFor(view, name)
    local key, count = RR.nameKey(name), 0
    for _, list in ipairs({ view.entries, view.drawn }) do
        for _, entry in ipairs(list) do
            if RR.nameKey(entry.name) == key then count = count + (entry.count or 1) end
        end
    end
    return count, math.max(0, math.min(view.cap - count, view.room))
end

-- Whether nothing happened to the raffle for so long that the server cancels it.
function Raffle.isStale(raffle, now)
    return now - raffle.activity > RR.option("InactiveDays") * 24 * 60 * 60
end

return Raffle
