-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks names, the rules of a raffle, the odds of a draw, and the file format. Run tests/run-tests.ps1.
package.path = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]+$") .. "/?.lua;" .. package.path
local T = require "stubs"
local eq = T.eq
require "RaffleRouser/Codec"
local RR = RaffleRouser
local Raffle, Codec = RR.Raffle, RR.Codec

-- Names ---------------------------------------------------------------------------------------
eq("trims and joins spaces", RR.cleanText("  Jane \t  Doe  ", 40), "Jane Doe")
eq("no line breaks", RR.cleanText("Jane\r\nDoe", 40), "Jane Doe")
eq("no rich text", RR.cleanText("<RGB:1,0,0>Jane <LINE>", 40), "Jane")
eq("no halo tags", RR.cleanText("[col=255,0,0]Jane[/]", 40), "Jane/")
eq("no chat colors", RR.cleanText("*red*Jane", 40), "redJane")
eq("a rebuilt tag is no tag", RR.cleanText("<<RGB:1,0,0>LINE>", 40):find("[<>]"), nil)
eq("40 characters", #RR.cleanText(("x"):rep(50), 40), 40)
eq("no space at the cut", RR.cleanText(("x"):rep(39) .. " yz", 40), ("x"):rep(39))
eq("not text", RR.cleanText({}, 40), "")
eq("keeps parentheses", RR.cleanText("Jane Doe (Rosewood)", 40), "Jane Doe (Rosewood)")
eq("key ignores case and spaces", RR.nameKey(" JANE   doe "), RR.nameKey("Jane Doe"))
eq("key keeps spelling", RR.nameKey("Jane Do") == RR.nameKey("Jane Doe"), false)
eq("prizes from lines", table.concat(RR.cleanPrizes("Car\n\n  Tool  box\r\n"), "|"), "Car|Tool box")
eq("prizes from a list", table.concat(RR.cleanPrizes({ "Car", 5, "", "Hat" }), "|"), "Car|Hat")
eq("at most 30 prizes", #RR.cleanPrizes(("x\n"):rep(99)), RR.MAX_PRIZES)
eq("whole", RR.isWhole(3, 1), true)
for name, value in pairs({ zero = 0, half = 1.5, text = "3", nan = 0 / 0, infinite = math.huge }) do
    eq("not whole: " .. name, RR.isWhole(value, 1), false)
end
eq("listed account", RR.isInList("bob", "amy; bob ;carl"), true)
eq("other capitals", RR.isInList("Bob", "amy;bob"), false)
eq("part of an account", RR.isInList("bo", "amy;bob"), false)
eq("no name", RR.isInList("", ";;"), false)

-- Options -------------------------------------------------------------------------------------
eq("default", RR.option("MaxEntryCap"), 20)
SandboxVars.RaffleRouser.MaxEntryCap = 5000
eq("at most the limit", RR.option("MaxEntryCap"), 100)
SandboxVars.RaffleRouser.MaxEntryCap = nil

-- Selling -------------------------------------------------------------------------------------
local function refuses(name, key, ok, reason)
    eq(name, not ok and reason and reason[1], "IGUI_RaffleRouser_" .. key)
end
local function newRaffle(cap, prizes)
    return Raffle.new("R1", "code", 7, "Car", cap, prizes or {}, 0)
end
refuses("needs a name", "NoTitle", Raffle.checkNew(" ", 10))
refuses("cap over the option", "BadCap", Raffle.checkNew("Car", 21))
refuses("cap of a half", "BadCap", Raffle.checkNew("Car", 1.5))
refuses("no cap", "BadCap", Raffle.checkNew("Car", nil))
eq("fine", Raffle.checkNew("Car", 20), true)

local raffle = newRaffle(10)
eq("not sold", Raffle.hasSold(raffle), false)
local first, last = Raffle.add(raffle, "Jane Doe", 4, "a")
eq("first numbers", first .. "-" .. last, "1-4")
first, last = Raffle.add(raffle, "Bob", 3, "b")
eq("next numbers", first .. "-" .. last, "5-7")
eq("sold", Raffle.hasSold(raffle), true)
refuses("over the cap", "OverCap", Raffle.canAdd(raffle, "Jane Doe", 7))
refuses("over the cap in other capitals", "OverCap", Raffle.canAdd(raffle, "  jane   DOE", 7))
eq("up to the cap", Raffle.canAdd(raffle, "jane doe", 6), true)
eq("another name has its own", Raffle.canAdd(raffle, "Jane Do", 10), true)
refuses("no name", "NoName", Raffle.canAdd(raffle, " <LINE> ", 1))
refuses("none", "BadQuantity", Raffle.canAdd(raffle, "Bob", 0))
refuses("a half", "BadQuantity", Raffle.canAdd(raffle, "Bob", 0.5))
refuses("negative", "BadQuantity", Raffle.canAdd(raffle, "Bob", -3))
Raffle.add(raffle, "JANE DOE", 1, "c")
eq("one entry per name", #Raffle.entries(raffle), 2)
eq("first spelling stays", Raffle.entries(raffle)[1].name, "Jane Doe")
eq("counted", Raffle.entries(raffle)[1].count, 5)
SandboxVars.RaffleRouser.MaxTickets = 10
refuses("bowl full", "OverTotal", Raffle.canAdd(raffle, "Carl", 3))
eq("bowl just full", Raffle.canAdd(raffle, "Carl", 2), true)
SandboxVars.RaffleRouser.MaxTickets = nil

refuses("more than the name has", "TooFew", Raffle.canRemove(raffle, "Bob", 4))
eq("takes the newest", table.concat(Raffle.remove(raffle, "jane doe", 2, "d"), ","), "4,8")
eq("leaves the rest", Raffle.countFor(raffle, "Jane Doe"), 3)
eq("numbers aren't used again", (Raffle.add(raffle, "Carl", 1, "e")), 9)
eq("remembers a request", Raffle.wasDone(raffle, "d"), true)
eq("a new request", Raffle.wasDone(raffle, "z"), false)

-- Editing -------------------------------------------------------------------------------------
refuses("cap locked", "CapLocked", Raffle.canEdit(raffle, 12))
eq("prizes still change", Raffle.canEdit(raffle, 10), true)
eq("cap before a sale", Raffle.canEdit(newRaffle(10), 12), true)
refuses("bad cap before a sale", "BadCap", Raffle.canEdit(newRaffle(10), 99))
Raffle.setPrizes(raffle, { "Car", "Hat" })

-- Closing, drawing, canceling -----------------------------------------------------------------
refuses("no draw while open", "NotClosed", Raffle.canDraw(raffle, 0))
refuses("no finish while open", "NotClosed", Raffle.canFinish(raffle))
eq("cancel while open", Raffle.canCancel(raffle), true)
refuses("no award before a draw", "NotDrawn", Raffle.canAward(raffle, 1, 0))
raffle.state = Raffle.CLOSED
refuses("no sale after closing", "NotOpen", Raffle.canAdd(raffle, "Bob", 1))
refuses("no removal after closing", "NotOpen", Raffle.canRemove(raffle, "Bob", 1))
refuses("no edit after closing", "NotOpen", Raffle.canEdit(raffle, 10))
refuses("no cancel after closing", "CancelClosed", Raffle.canCancel(raffle))
eq("reopen before a draw", Raffle.canReopen(raffle), true)
refuses("no such prize", "NoSuchPrize", Raffle.canDraw(raffle, 3))
refuses("prize isn't a number", "NoSuchPrize", Raffle.canDraw(raffle, nil))
eq("draw", Raffle.canDraw(raffle, 1), true)
local drawn = Raffle.draw(raffle, 1, "f", function(n) return n - 1 end)
eq("drew the last ticket", drawn.number .. drawn.name .. drawn.prize, "9CarlCar")
eq("it's out of the bowl", Raffle.countFor({ tickets = raffle.tickets, drawn = {} }, "Carl"), 0)
eq("prize is awarded", raffle.prizes[1].ticket, 9)
refuses("no reopening after a draw", "AlreadyDrawn", Raffle.canReopen(raffle))
refuses("no cancel after a draw", "CancelDrawn", Raffle.canCancel(raffle))
eq("state for the menu", Raffle.menuState(raffle), "drawn")
drawn = Raffle.draw(raffle, 1, "g", function() return 0 end)
eq("a second draw for the prize takes it over", raffle.prizes[1].ticket, drawn.number)
eq("award", Raffle.canAward(raffle, 2, 9), true)
Raffle.award(raffle, 2, 9)
eq("awarded", raffle.prizes[2].ticket, 9)
Raffle.award(raffle, 2, 0)
eq("mark taken off", raffle.prizes[2].ticket, nil)
refuses("ticket wasn't drawn", "NoSuchTicket", Raffle.canAward(raffle, 2, 5))
while #raffle.tickets > 0 do Raffle.draw(raffle, 0, "h", function() return 0 end) end
refuses("empty bowl", "NoTickets", Raffle.canDraw(raffle, 0))
eq("finish", Raffle.canFinish(raffle), true)

-- Odds: over 10,000 draws from 20 tickets, each wins about 500 times. Six standard deviations is 131.
math.randomseed(42)
local wins = {}
for i = 1, 20 do wins[i] = 0 end
for _ = 1, 10000 do
    local r = newRaffle(20)
    Raffle.add(r, "Jane", 20, "a")
    local number = Raffle.draw(r, 0, "b", function(n) return math.random(0, n - 1) end).number
    wins[number] = wins[number] + 1
end
local worst = 0
for i = 1, 20 do worst = math.max(worst, math.abs(wins[i] - 500)) end
eq("odds are even (worst is off by " .. worst .. ")", worst < 131, true)

-- A big raffle, start to finish ---------------------------------------------------------------
raffle = newRaffle(20)
for buyer = 1, 15 do
    eq("buyer " .. buyer, Raffle.canAdd(raffle, "Buyer " .. buyer, 20), true)
    Raffle.add(raffle, "Buyer " .. buyer, 20, "r" .. buyer)
end
eq("300 tickets", #raffle.tickets, 300)
raffle.state = Raffle.CLOSED
local seen, twice = {}, false
for i = 1, 300 do
    local number = Raffle.draw(raffle, 0, "d" .. i, function(n) return math.random(0, n - 1) end).number
    twice = twice or seen[number] == true
    seen[number] = true
end
eq("no ticket drawn twice", twice, false)

-- What clients get ----------------------------------------------------------------------------
raffle = newRaffle(10, { "Car" })
raffle.account = "secretAccount"
Raffle.add(raffle, "Jane", 4, "a")
local function contains(value, wanted)
    if type(value) ~= "table" then return value == wanted end
    for k, v in pairs(value) do
        if contains(k, wanted) or contains(v, wanted) then return true end
    end
    return false
end
local view = Raffle.publicView(raffle)
eq("no account in the view", contains(view, "secretAccount"), false)
eq("no link code in the view", contains(view, "code"), false)
eq("the staff's list has the account", Raffle.staffView(raffle).account, "secretAccount")
local has, room = Raffle.roomFor(view, " jane")
eq("the form's numbers", has .. "/" .. room, "4/6")

eq("fresh", Raffle.isStale(raffle, 7 * 86400), false)
eq("stale", Raffle.isStale(raffle, 7 * 86400 + 1), true)

-- File format ---------------------------------------------------------------------------------
raffle.title, raffle.prizes = "Tab\tand\\back\nslash", { { text = "Car" }, { text = "Hat", ticket = 2 } }
raffle.drawn = { { number = 2, name = "Bob", prize = "Hat" }, { number = 3, name = "Amy" } }
local lines = Codec.encode({ world = "w", sequence = 5, nextId = 9, raffles = { raffle, newRaffle(3) } })
local state = Codec.decode(lines)
eq("same text again", table.concat(Codec.encode(state), "\n"), table.concat(lines, "\n"))
eq("title", state.raffles[1].title, raffle.title)
eq("tickets", #state.raffles[1].tickets, 4)
eq("no prize stays nil", state.raffles[1].drawn[2].prize, nil)
eq("no award stays nil", state.raffles[1].prizes[1].ticket, nil)
eq("two raffles", #state.raffles, 2)
lines[#lines] = nil
eq("cut off", (Codec.decode(lines)), nil)
eq("empty file", (Codec.decode({})), nil)
eq("other file", (Codec.decode({ "hello", "END" })), nil)

T.done()
