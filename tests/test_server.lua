-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks the server's side on stubs: who may do what, what each player is told, what happens to the bowls, and that
-- raffles survive a restart. Run tests/run-tests.ps1.
package.path = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]+$") .. "/?.lua;" .. package.path
local T = require "stubs"
local eq = T.eq
require "RaffleRouser/Server"
require "RaffleRouser/Recipes"
local RR = RaffleRouser
local Server, Store = RR.Server, RR.Store

triggerEvent("OnInitGlobalModData", true)

local requests = 0
local function command(player, name, args)
    args = args or {}
    requests = requests + 1
    args.request = args.request or ("q" .. requests)
    triggerEvent("OnClientCommand", RR.ID, name, player, args)
    local result = T.lastTo(player, "result")
    return result.ok, result.reason and result.reason[1]:gsub("IGUI_RaffleRouser_", "")
end
local function act(player, action, args)
    args.action = action
    requests = requests + 1
    args.request = args.request or ("q" .. requests)
    local ok = Server.finishAction(player, args)
    local result = T.lastTo(player, "result")
    return ok, not ok and result.reason[1]:gsub("IGUI_RaffleRouser_", "") or nil
end
local function why(_, reason) return reason end
local function told(player) return T.lastTo(player, "announce") end
local function forget() T.sent = {} end

local amy, bob = T.newPlayer("amyAccount", 0, 0), T.newPlayer("bobAccount", 5, 0)
local far = T.newPlayer("farAccount", 45, 0)
local staff = T.newPlayer("staffAccount", 500, 500, true)
local pen = T.givePen(amy)
local bowl = T.giveBowl(amy)

-- Starting ------------------------------------------------------------------------------------
eq("not without the bowl", why(command(bob, "start", { bowl = bowl.id, title = "Car", cap = 10 })), "NoBowl")
SandboxVars.RaffleRouser.WhoCanStart = 3
eq("staff only", why(command(amy, "start", { bowl = bowl.id, title = "Car", cap = 10 })), "MayNotStart")
SandboxVars.RaffleRouser.WhoCanStart = 2
eq("approved only", why(command(amy, "start", { bowl = bowl.id, title = "Car", cap = 10 })), "MayNotStart")
SandboxVars.RaffleRouser.ApprovedAccounts = "zoe; amyAccount"
eq("approved", (command(amy, "start", { bowl = bowl.id, title = "Car", cap = 10, prizes = { "A car" } })), true)
SandboxVars.RaffleRouser.WhoCanStart = nil
eq("bowl's name", bowl.name, "Raffle Bowl (Car)")
eq("the client has it too", T.synced[bowl.id].name, "Raffle Bowl (Car)")
eq("clients know there's a raffle", T.lastTo(bob, "active").active, true)
eq("bowl in use", why(command(amy, "start", { bowl = bowl.id, title = "Hat", cap = 10 })), "BowlInUse")
local car = Store.all()[1]

-- Selling and removing ------------------------------------------------------------------------
forget()
eq("sale", (act(amy, "add", { bowl = bowl.id, name = "Jane Doe", quantity = 3 })), true)
eq("seller's client announces it", told(amy).kind .. told(amy).quantity .. told(amy).name .. told(amy).title,
    "added3Jane DoeCar")
act(amy, "add", { bowl = bowl.id, name = "Bob", quantity = 2 })
act(amy, "remove", { bowl = bowl.id, name = "bob", quantity = 1 })
eq("removal too", told(amy).kind .. told(amy).name, "removedbob")
eq("nobody else is told: the chat does that", told(bob), nil)
eq("not forced by default", told(amy).forced, RR.ANNOUNCE_NONE)
far.x = 60
eq("sale is logged", T.logHas('account="amyAccount" action=add raffle=R1 title="Car" name="Jane Doe" quantity=3 first=1 last=3'),
    true)
eq("over the cap", why(act(amy, "add", { bowl = bowl.id, name = "JANE  DOE", quantity = 8 })), "OverCap")

pen.tags.write = nil
eq("no pen", why(act(amy, "add", { bowl = bowl.id, name = "Zed", quantity = 1 })), "NoWritingTool")
eq("no pen, before it starts", why(command(amy, "prepare", { action = "add", bowl = bowl.id, name = "Zed", quantity = 1 })),
    "NoWritingTool")
eq("removing needs none", (command(amy, "prepare", { action = "remove", bowl = bowl.id, name = "Bob", quantity = 1 })),
    true)
eq("nothing changed", #car.tickets, 4)
pen.tags.write = true
amy.traits.illiterate = true
eq("can't write", why(act(amy, "add", { bowl = bowl.id, name = "Zed", quantity = 1 })), "ContextMenu_Illiterate")
amy.traits.illiterate = nil

local sale = { bowl = bowl.id, name = "Zed", quantity = 1, request = "same" }
act(amy, "add", sale)
eq("a repeated sale", why(act(amy, "add", sale)), "AlreadyDone")
eq("sold once", RR.Raffle.countFor(car, "Zed"), 1)
eq("no request ID", why(act(amy, "add", { bowl = bowl.id, name = "Zed", quantity = 1, request = 5 })), "BadRequest")

-- Forged commands -----------------------------------------------------------------------------
local before = #car.tickets
for _, name in ipairs({ "edit", "award", "close", "reopen", "finish", "cancel" }) do
    eq("forged " .. name, why(command(bob, name, { bowl = bowl.id, cap = 10, prizes = {} })), "NoBowl")
end
eq("forged sale", why(act(bob, "add", { bowl = bowl.id, name = "Bob", quantity = 1 })), "NoBowl")
eq("it's logged", T.logHas('account="bobAccount" action=rejected command="add" reason="IGUI_RaffleRouser_NoBowl"'), true)
for _, name in ipairs({ "staffList", "staffMove", "staffCancel" }) do
    eq("forged " .. name, why(command(bob, name, { raffle = "R1", bowl = bowl.id })), "NotStaff")
end
local copy = T.giveBowl(bob)
copy.modData[RR.ID] = { raffle = car.id, code = car.code, title = "Car", state = "open" }
eq("a copied link code", why(command(bob, "close", { bowl = copy.id })), "NoRaffle")
eq("the copy is cleared", copy.modData[RR.ID].raffle, false)
eq("no arguments", why(command(bob, "view")), "NoRaffle")
triggerEvent("OnClientCommand", RR.ID, "nonsense", bob, nil)
triggerEvent("OnClientCommand", "OtherMod", "close", amy, { bowl = bowl.id })
triggerEvent("OnClientCommand", RR.ID, "close", bob, nil)
eq("nothing changed", #car.tickets .. car.state, before .. "open")

-- Viewing -------------------------------------------------------------------------------------
eq("holder views", (command(amy, "view", { bowl = bowl.id, purpose = "add" })), true)
eq("purpose comes back", T.lastTo(amy, "view").purpose, "add")
eq("not without the bowl's code", why(command(bob, "view", { bowl = bowl.id })), "NoRaffle")
eq("not by the raffle's ID", why(command(bob, "view", { raffle = "R1" })), "NotStaff")
eq("staff can", (command(staff, "view", { raffle = "R1" })), true)
eq("staff: no such raffle", why(command(staff, "view", { raffle = "R99" })), "NoRaffle")

-- A bowl that isn't carried: the client has its link code from the item.
amy.inventory:Remove(bowl)
local function look(id, code) return why(command(bob, "view", { bowl = id, code = code })) or "yes" end
eq("not in anyone's hands", why(command(amy, "close", { bowl = bowl.id })), "NoBowl")
eq("with the code", look(bowl.id, bowl.modData[RR.ID].code), "yes")
eq("what bob sees", T.lastTo(bob, "view").view.total, 5)
eq("a bowl whose raffle was moved", look(bowl.id, "old"), "NoRaffle")
eq("another bowl's ID", look(bowl.id + 1000, car.code), "NoRaffle")
eq("not an ID", look("x", car.code), "NoRaffle")
eq("viewing is all it's good for", why(command(bob, "close", { bowl = bowl.id, code = car.code })), "NoBowl")

-- In a bag, on another player: control follows the bowl.
local bag = bob.inventory:AddItem(instanceItem("Base.Bag"))
bag.inside = T.newInventory()
bag.inside:AddItem(bowl)
T.givePen(bob)
eq("the new holder sells", (act(bob, "add", { bowl = bowl.id, name = "Zed", quantity = 1 })), true)
eq("the old one can't", why(act(amy, "add", { bowl = bowl.id, name = "Zed", quantity = 1 })), "NoBowl")
eq("last account", car.account, "bobAccount")
bag.inside:Remove(bowl)
amy.inventory:AddItem(bowl)

-- Two raffles at once -------------------------------------------------------------------------
local hatBowl = T.giveBowl(amy)
command(amy, "start", { bowl = hatBowl.id, title = "Hat", cap = 2 })
local hat = Store.find("R2")
act(amy, "add", { bowl = hatBowl.id, name = "Jane Doe", quantity = 2 })
eq("own cap", why(act(amy, "add", { bowl = hatBowl.id, name = "Jane Doe", quantity = 1 })), "OverCap")
eq("own numbers", hat.tickets[1].number, 1)
eq("the other is as it was", RR.Raffle.countFor(car, "Jane Doe"), 3)

-- Closing and drawing -------------------------------------------------------------------------
forget()
eq("no draw while open", why(act(amy, "draw", { bowl = bowl.id, prize = 0 })), "NotClosed")
eq("close", (command(amy, "close", { bowl = bowl.id })), true)
eq("holder is told the total", told(amy).total, 6)
eq("state for the menu", T.synced[bowl.id].modData[RR.ID].state, "closed")
eq("no cancel now", why(command(amy, "cancel", { bowl = bowl.id })), "CancelClosed")
eq("reopen", (command(amy, "reopen", { bowl = bowl.id })), true)
command(amy, "close", { bowl = bowl.id })
eq("draw", (act(amy, "draw", { bowl = bowl.id, prize = 1, request = "draw1" })), true)
eq("a repeated draw", why(act(amy, "draw", { bowl = bowl.id, prize = 1, request = "draw1" })), "AlreadyDone")
eq("one ticket", amy.inventory:countOf(RR.TICKET), 1)
eq("left in the bowl", #car.tickets, 5)
local ticket = amy.inventory:getAllTypeRecurse(RR.TICKET):get(0)
eq("ticket's name", ticket.name, "Raffle Winner (" .. told(amy).name .. ")")
eq("ticket's tooltip", ticket.modData.Tooltip, "Raffle: Car\nTicket: #" .. told(amy).number .. "\nWinner: " .. told(amy).name ..
    "\nPrize: A car")
eq("and the prize", told(amy).prize, "A car")
eq("no reopening", why(command(amy, "reopen", { bowl = bowl.id })), "AlreadyDrawn")
eq("no cancel", why(command(amy, "cancel", { bowl = bowl.id })), "CancelDrawn")
eq("take the award back", (command(amy, "award", { bowl = bowl.id, prize = 1, ticket = 0 })), true)
eq("it's gone", car.prizes[1].ticket, nil)

amy.inventory.capacity = 1
eq("draw with a full inventory", (act(amy, "draw", { bowl = bowl.id, prize = 0 })), true)
eq("the ticket is on the ground", T.ground[1].fullType, RR.TICKET)
amy.inventory.capacity = 1000

-- No account ever leaves for a player who isn't staff.
local function hasAccount(value)
    if type(value) == "string" then return value:find("Account", 1, true) ~= nil end
    if type(value) ~= "table" then return false end
    for _, inside in pairs(value) do
        if hasAccount(inside) then return true end
    end
    return false
end
local leaked = false
for _, sent in ipairs(T.sent) do leaked = leaked or (sent.player ~= staff and hasAccount(sent.args)) end
eq("no account is sent to players", leaked, false)
eq("nor on the bowl", hasAccount(bowl.modData), false)

-- Restart -------------------------------------------------------------------------------------
local function restart(isNewGame)
    triggerEvent("OnInitGlobalModData", isNewGame or false)
    car, hat = Store.find("R1"), Store.find("R2")
end
restart()
eq("survives a restart", #Store.all() .. "/" .. #car.tickets .. "/" .. #car.drawn .. car.state, "2/4/2closed")
eq("still in control", (act(amy, "draw", { bowl = bowl.id, prize = 0 })), true)
T.stopWritingAfter = 3
eq("the server stops while writing", pcall(Store.save), false)
T.stopWritingAfter = nil
restart()
eq("the other file is used", #car.tickets, 3)
command(amy, "close", { bowl = hatBowl.id })
restart()
eq("and newer changes after it", hat.state, "closed")
local worldId = T.globalModData[RR.ID].world
T.globalModData = {}
restart()
eq("an old world that lost its ID", #Store.all() .. T.globalModData[RR.ID].world, "2" .. worldId)
T.globalModData = {}
restart(true)
eq("a new world has no raffles", #Store.all(), 0)
eq("its ID is new", T.globalModData[RR.ID].world ~= worldId, true)
T.globalModData = { [RR.ID] = { world = worldId } }
restart()
eq("the old world still has them", #Store.all(), 2)
eq("raffles aren't in global mod data", next(T.globalModData[RR.ID], (next(T.globalModData[RR.ID]))), nil)

-- Staff ---------------------------------------------------------------------------------------
eq("staff list", (command(staff, "staffList")), true)
eq("has the last account", T.lastTo(staff, "staffList").raffles[1].account, "amyAccount")
T.players = { bob, far, staff } -- amy is offline
local spare = T.giveBowl(staff)
eq("move while the bowl is away", (command(staff, "staffMove", { raffle = "R1", bowl = spare.id })), true)
eq("spare runs it", spare.name, "Raffle Bowl (Car)")
eq("not onto a bowl in use", why(command(staff, "staffMove", { raffle = "R2", bowl = spare.id })), "BowlInUse")
T.players = { amy, bob, far, staff }
eq("the first holder has no control", why(act(amy, "draw", { bowl = bowl.id, prize = 0 })), "NoRaffle")
eq("their bowl is an unused one", bowl.name .. tostring(bowl.custom), "Raffle Bowlfalse")
eq("on their client too", T.synced[bowl.id].name, "Raffle Bowl")
hatBowl.modData[RR.ID].state = "open"
eq("staff move to their own bowl", (command(staff, "staffMove", { raffle = "R2", bowl = T.giveBowl(staff).id })), true)
eq("an online holder's bowl is cleared at once", hatBowl.modData[RR.ID].raffle, false)
eq("staff cancel after a draw", (command(staff, "staffCancel", { raffle = "R1" })), true)
eq("its holder's client announces it", told(staff).kind, "canceled")
eq("spare is unused", spare.name, "Raffle Bowl")
eq("tickets handed out are kept", amy.inventory:countOf(RR.TICKET) > 0, true)

-- Inactivity and the sweep
hatBowl.modData[RR.ID].raffle, hatBowl.modData[RR.ID].code = "R1", "old"
triggerEvent("EveryTenMinutes")
eq("a stale bowl is cleared by itself", hatBowl.modData[RR.ID].raffle, false)
eq("not inactive yet", #Store.all(), 1)
T.now = T.now + 8 * 86400
triggerEvent("EveryTenMinutes")
eq("inactive for 8 days", #Store.all(), 0)
eq("logged as the server's", T.logHas("account=server action=expire raffle=R2"), true)
eq("its holder is told, but doesn't announce it", T.lastTo(staff, "ended").title, "Hat")
eq("clients know there's none", T.lastTo(bob, "active").active, false)

-- Making, recycling, finishing ----------------------------------------------------------------
local function recipeData(consumed, created)
    return { getAllConsumedItems = function() return T.list(consumed) end,
        getAllCreatedItems = function() return T.list(created) end }
end
local function make(source)
    local made = T.giveBowl(amy)
    RR.onMakeBowl(recipeData({ instanceItem("Base.SheetPaper2"), source }, { made }), amy)
    return made
end
local clay = instanceItem("Base.ClayBowl")
clay:setName("Grandma's Bowl")
clay:setCustomName(true)
clay.modData.OtherMod = { marks = { "rose" }, level = 3 }
local made = make(clay)
clay.modData.OtherMod.marks[1] = "changed later"
eq("a made bowl can be recycled", RR.onTestRecycle(made, amy), true)
RR.onRecycleBowl(recipeData({ made }, {}), amy)
local back = T.sentItems[#T.sentItems]
eq("type", back.fullType, "Base.ClayBowl")
eq("custom name", back.name .. tostring(back.custom), "Grandma's Bowltrue")
eq("mod data", back.modData.OtherMod.marks[1] .. back.modData.OtherMod.level, "rose3")
eq("no raffle data", back.modData[RR.ID], nil)

-- Another mod's bowl, worn
local wooden = instanceItem("OtherMod.WoodenBowl")
wooden.condition = 3
made = make(wooden)
RR.onRecycleBowl(recipeData({ made }, {}), amy)
back = T.sentItems[#T.sentItems]
eq("another mod's bowl comes back, as worn as it was", back.fullType .. back.condition, "OtherMod.WoodenBowl3")
made = make(wooden)
made.modData[RR.ID].original.condition = 0 / 0
RR.onRecycleBowl(recipeData({ made }, {}), amy)
eq("a forged condition is ignored", T.sentItems[#T.sentItems].condition, 10)
made = make(wooden)
T.bowlTypes["OtherMod.WoodenBowl"] = nil
RR.onRecycleBowl(recipeData({ made }, {}), amy)
eq("a plain bowl once its mod is gone", T.sentItems[#T.sentItems].fullType, "Base.Bowl")
T.bowlTypes["OtherMod.WoodenBowl"] = true

-- Markings from the Item Personalization mod
local MARKS = "condition:ItemPersonalization_Marks"
local function turnedBack(before, now)
    local marked = instanceItem("Base.Bowl")
    marked.modData[MARKS] = before
    local raffleBowl = make(marked)
    raffleBowl.modData[MARKS] = now
    RR.onRecycleBowl(recipeData({ raffleBowl }, {}), amy)
    return T.sentItems[#T.sentItems].modData[MARKS], raffleBowl
end
local rose, star = { method = "etch", text = "a rose" }, { method = "paint", text = "a star", color = { r = 1 } }
local marks, raffleBowl = turnedBack({ rose }, { rose, star })
eq("a marking added since is kept", #marks .. marks[2].text .. marks[2].color.r, "2a star1")
eq("as a copy", marks[2] ~= raffleBowl.modData[MARKS][2], true)
eq("a changed one, too", (turnedBack({ rose }, { { method = "etch", kind = "scratched" } }))[1].kind, "scratched")
eq("removed ones stay removed", #(turnedBack({ rose }, {})), 0)
eq("never handed on: the original's", (turnedBack({ rose }, nil))[1].text, "a rose")
eq("none at all", (turnedBack(nil, nil)), nil)
eq("something else there is ignored", (turnedBack({ rose }, "x"))[1].text, "a rose")

made = make(instanceItem("Base.Bowl"))
made.modData[MARKS] = { star }
command(amy, "start", { bowl = made.id, title = "100% Pie", cap = 5 })
eq("not with a raffle", RR.onTestRecycle(made, amy), false)
made.modData[RR.ID].raffle = false
eq("not with forged data either", RR.onTestRecycle(made, amy), false)
local running = Store.byBowl(made.id)
made.modData[RR.ID].raffle = running.id
act(amy, "add", { bowl = made.id, name = 'Al "Ace" Doe', quantity = 1 })
eq("quotes can't forge log fields", T.logHas([[name="Al 'Ace' Doe"]]), true)
amy.inventory:Remove(made)
RR.onRecycleBowl(recipeData({ made }, {}), amy)
local replacement = T.sentItems[#T.sentItems]
eq("a raffle outlives its bowl", replacement.name, "Raffle Bowl (100% Pie)")
eq("with its markings", replacement.modData[MARKS][1].text, "a star")
command(amy, "close", { bowl = replacement.id })
act(amy, "draw", { bowl = replacement.id, prize = 0 })
eq("percent sign is doubled for the game", T.sentItems[#T.sentItems].modData.Tooltip:match("^[^\n]*"), "Raffle: 100%% Pie")
eq("finish", (command(amy, "finish", { bowl = replacement.id })), true)
back = T.sentItems[#T.sentItems]
eq("original again", back.fullType .. back.name .. tostring(back.custom), "Base.BowlBowlnil")
eq("finishing keeps the markings, too", back.modData[MARKS][1].text, "a star")
back.modData[MARKS] = nil
eq("nothing else added", next(back.modData), nil)
eq("Raffle Bowl is gone", RR.findBowl(amy, replacement.id), nil)
eq("archived", T.logHas("action=archive raffle=" .. running.id), true)

local forged = T.giveBowl(amy)
forged.modData[RR.ID] = { raffle = false, code = false, original = { type = "Base.Katana", name = false, data = {} } }
RR.onRecycleBowl(recipeData({ forged }, {}), amy)
eq("a forged original is a plain bowl", T.sentItems[#T.sentItems].fullType, "Base.Bowl")
RR.onRecycleBowl(recipeData({ T.giveBowl(amy) }, {}), amy)
eq("a spawned one too", T.sentItems[#T.sentItems].fullType, "Base.Bowl")

command(amy, "start", { bowl = forged.id, title = "Oops", cap = 5 })
forget()

SandboxVars.RaffleRouser.ForcedAnnouncements = RR.ANNOUNCE_GENERIC
act(amy, "add", { bowl = forged.id, name = "Jane", quantity = 2 })
eq("the client is told what's forced", told(amy).forced, RR.ANNOUNCE_GENERIC)
eq("and all facts: its player may want to announce more", told(amy).name, "Jane")
SandboxVars.RaffleRouser.ForcedAnnouncements = nil
eq("holder cancels", (command(amy, "cancel", { bowl = forged.id })), true)
eq("cancel is told", told(amy).kind, "canceled")
eq("unused again", RR.onTestRecycle(forged, amy), true)

-- What the recipe takes
local paper = instanceItem("Base.SheetPaper2")
local empty, locked = true, nil
function paper:isEmptyPages() return empty end
function paper:getLockedBy() return locked end
eq("blank paper", RR.onTestMake(paper, amy), true)
empty = false
eq("written paper", RR.onTestMake(paper, amy), false)
empty, locked = true, "bob"
eq("locked paper", RR.onTestMake(paper, amy), false)
locked, paper.custom = nil, true
eq("titled paper", RR.onTestMake(paper, amy), false)
local wet = instanceItem("Base.Bowl")
wet.fluid = { isEmpty = function() return false end }
eq("bowl with water", RR.onTestMake(wet, amy), false)
wet.fluid = { isEmpty = function() return true end }
eq("empty bowl", RR.onTestMake(wet, amy), true)
eq("another mod's bowl", RR.onTestMake(instanceItem("OtherMod.WoodenBowl"), amy), true)
eq("food with the bowl tag", RR.onTestMake(instanceItem("OtherMod.BowlOfNuts"), amy), false)
eq("something else", RR.onTestMake(instanceItem("Base.Pot"), amy), false)

eq("every text exists", next(T.missing), nil)
T.done()
