-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks the client's side on stubs: the options in the right-click menus, what the windows send, the announcements,
-- and the mod option. Run tests/run-tests.ps1.
package.path = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]+$") .. "/?.lua;" .. package.path
local T = require "stubs"
local eq = T.eq
T.server, T.client = false, true

-- UI stubs: every widget is a table that remembers its text ---------------------------------------
for _, name in ipairs({ "ISUI/ISCollapsableWindowJoypad", "ISUI/ISComboBox", "ISUI/ISLabel", "ISUI/ISScrollingListBox",
    "ISUI/ISTextEntryBox" }) do
    package.preload[name] = function() return true end
end
UIFont = { Small = "Small" }
Keyboard = { KEY_ESCAPE = 1, KEY_RETURN = 28 }
Joypad = { BButton = 1 }
JoypadState = { players = {} }
getTextManager = function()
    return { getFontHeight = function(_, font) return 15 end, MeasureStringX = function(_, font, text) return 7 * #text end,
        WrapText = function(_, font, text, width) return text end }
end
getPlayerScreenLeft = function(player) return 0 end
getPlayerScreenTop = function(player) return 0 end
getPlayerScreenWidth = function(player) return 1920 end
getPlayerScreenHeight = function(player) return 1080 end

local function widget(o)
    function o:initialise() end
    function o:instantiate() end
    return o
end
ISLabel = {}
function ISLabel:new(x, y, height, name, r, g, b, a, font, bLeft)
    local o = widget({ name = name })
    function o:setName(newName) self.name = newName end
    function o:setColor(red, green, blue) end
    return o
end
ISTextEntryBox = {}
function ISTextEntryBox:new(title, x, y, width, height)
    local o = widget({ text = title, editable = true })
    function o:getInternalText() return self.text end
    function o:setMaxTextLength(length) self.maxLength = length end
    function o:setOnlyNumbers(onlyNumbers) self.onlyNumbers = onlyNumbers end
    function o:setMultipleLine(multiple) end
    function o:setMaxLines(max) end
    function o:setEditable(editable) self.editable = editable end
    function o:focus() self.focused = true end
    function o:type(text)
        self.text = text
        if self.onTextChangeFunction then self.onTextChangeFunction(self.target, self) end
    end
    return o
end
ISComboBox = {}
function ISComboBox:new(x, y, width, height, target, onChange, onChangeArg1, onChangeArg2)
    local o = widget({ options = {}, selected = 0 })
    function o:addOptionWithData(option, data, tooltip) self.options[#self.options + 1] = { text = option, data = data } end
    function o:getOptionData(index) return self.options[index] and self.options[index].data end
    return o
end
ISScrollingListBox = {}
function ISScrollingListBox:new(x, y, width, height)
    local o = widget({ items = {}, selected = 1 })
    function o:setFont(font, padY) end
    function o:addItem(name, item, tooltip) self.items[#self.items + 1] = { text = name, item = item } end
    return o
end

local shown -- the last window that opened, or nil
ISCollapsableWindowJoypad = {}
function ISCollapsableWindowJoypad:derive(name) return setmetatable({}, { __index = self }) end
function ISCollapsableWindowJoypad:new(x, y, width, height)
    local o = setmetatable({ width = width, height = height, children = {}, joypadButtonsY = {} }, { __index = self })
    return o
end
function ISCollapsableWindowJoypad:initialise() end
function ISCollapsableWindowJoypad:instantiate() self:createChildren() end
function ISCollapsableWindowJoypad:createChildren() end
function ISCollapsableWindowJoypad:titleBarHeight() return 16 end
function ISCollapsableWindowJoypad:addChild(child) self.children[#self.children + 1] = child end
function ISCollapsableWindowJoypad:insertNewLineOfButtons(...) self:insertNewListOfButtons({ ... }) end
function ISCollapsableWindowJoypad:insertNewListOfButtons(list) table.insert(self.joypadButtonsY, list) end
function ISCollapsableWindowJoypad:setWantKeyEvents(want) end
function ISCollapsableWindowJoypad:setX(x) end
function ISCollapsableWindowJoypad:setY(y) end
function ISCollapsableWindowJoypad:setHeight(height) self.height = height end
function ISCollapsableWindowJoypad:setVisible(visible) end
function ISCollapsableWindowJoypad:addToUIManager() shown = self end
function ISCollapsableWindowJoypad:removeFromUIManager() if shown == self then shown = nil end end

---@type any
local queued
ISTimedActionQueue = { add = function(action) queued = action end }
ISInventoryPane = { getActualItems = function(items) return items end }
ISInventoryPaneContextMenu = { addToolTip = function() return {} end }

local modOptions = {}
PZAPI = { ModOptions = { load = function(self) end } }
function PZAPI.ModOptions:create(modOptionsID, name)
    local options = {}
    function options:addComboBox(id, comboName, tooltip)
        local combo = { items = {} }
        function combo:addItem(item, selected)
            self.items[#self.items + 1] = item
            if selected then self.selected = #self.items end
        end
        function combo:getValue() return self.selected end
        modOptions[id] = combo
        return combo
    end
    function options:addDescription(text) end
    function options:addButton(id, buttonName, tooltip, func, target, arg1) modOptions[id] = func end
    return options
end
MainOptions = { instance = { gameOptions = { onChange = function(self, option) self.changed = true end } } }
function MainOptions:addModOptionsPanel()
    self.isBuilt = true
    modOptions.Level.element = { getOptionTooltip = function(box, index) return nil end }
end

local sent = {}
sendClientCommand = function(player, module, command, args)
    sent[#sent + 1] = { player = player, command = command, args = args }
end
local function last() return sent[#sent] end

require "RaffleRouser/Announce"
require "RaffleRouser/Menu"
local RR = RaffleRouser

local amy = T.newPlayer("amy")
local function receive(command, args) triggerEvent("OnServerCommand", RR.ID, command, args) end
local function answer(ok, reason) receive("result", { request = last().args.request, ok = ok, reason = reason }) end

-- Menus ---------------------------------------------------------------------------------------
local function newMenu()
    local menu = { options = {} }
    function menu:addOption(name, target, onSelect, ...)
        local option = { name = name, params = { ... } }
        function option.pick() onSelect(target, unpack(option.params)) end
        self.options[#self.options + 1] = option
        return option
    end
    function menu:getNew(parentContext) return newMenu() end
    function menu:addSubMenu(option, sub) option.sub = sub end
    function menu:find(name)
        for _, option in ipairs(self.options) do
            if option.name == name then return option end
            local inside = option.sub and option.sub:find(name)
            if inside then return inside end
        end
        return nil
    end
    function menu:names()
        local names = {}
        for i, option in ipairs(self.options) do names[i] = option.name end
        return table.concat(names, ", ")
    end
    return menu
end
local function inventoryMenu(items)
    local menu = newMenu()
    triggerEvent("OnFillInventoryObjectContextMenu", 0, menu, items)
    return menu
end

eq("ordinary bowls have no options", #inventoryMenu({ instanceItem("Base.Bowl") }).options, 0)
local bowl = T.giveBowl(amy)
eq("unused bowl", inventoryMenu({ bowl }):names(), "Start Raffle...")
SandboxVars.RaffleRouser.WhoCanStart = 3
eq("may not start", inventoryMenu({ bowl }):find("Start Raffle...").notAvailable, true)
SandboxVars.RaffleRouser.WhoCanStart = nil

local data = { raffle = "R1", code = "c", title = "Car", state = "open" }
bowl.modData[RR.ID] = data
local menu = inventoryMenu({ bowl })
eq("named after the raffle", menu:names(), "Raffle: Car")
eq("open", menu.options[1].sub:names(),
    "Add Tickets..., Remove Tickets..., View Entries, Edit Prizes and Cap..., Close Entries, Cancel Raffle...")
eq("no pen", menu:find("Add Tickets...").toolTip.description, "You need something to write with.")
eq("removing needs none", menu:find("Remove Tickets...").notAvailable, nil)
local pen = T.givePen(amy)
eq("pen", inventoryMenu({ bowl }):find("Add Tickets...").notAvailable, nil)
amy.dark = true
eq("dark", inventoryMenu({ bowl }):find("Add Tickets...").toolTip.description, "ContextMenu_TooDark")
amy.dark = nil
data.state = "closed"
eq("closed", inventoryMenu({ bowl }).options[1].sub:names(), "Draw Ticket, View Entries, Reopen Entries, Finish Raffle")
eq("finishing warns", inventoryMenu({ bowl }):find("Finish Raffle").toolTip.description:match("only do this once[%a ]+"),
    "only do this once all the prizes have been handed out")
eq("but can be picked", inventoryMenu({ bowl }):find("Finish Raffle").notAvailable, nil)
data.state = "drawn"
eq("drawn", inventoryMenu({ bowl }).options[1].sub:names(),
    "Draw Ticket, View Entries, Award Prizes..., Finish Raffle")
data.state = "open"
menu = inventoryMenu({ bowl })
menu:find("Close Entries").pick()
eq("close is sent", last().command .. last().args.bowl, "close" .. bowl.id)

local other = instanceItem(RR.BOWL)
other.modData[RR.ID] = data
menu = inventoryMenu({ other })
eq("in the loot window: only a look", menu:names(), "View Raffle Entries: Car")
menu.options[1].pick()
eq("asks for the bowl", last().command .. last().args.bowl .. last().args.purpose, "view" .. other.id .. "entries")
eq("with its code", last().args.code, "c")

local function worldMenu(player)
    local world = newMenu()
    T.players[1] = player
    triggerEvent("OnFillWorldObjectContextMenu", 0, world, {}, false)
    T.players[1] = amy
    return world:names()
end
local staff = T.newPlayer("staff", 0, 0, true)
eq("staff: no raffles on the server", worldMenu(staff), "")
receive("active", { active = true })
eq("staff: the list", worldMenu(staff), "Raffles (Staff)...")
eq("others: nothing in the world", worldMenu(amy), "")

-- Windows -------------------------------------------------------------------------------------
local function press(title)
    for _, button in ipairs(shown.buttons) do
        if button.title == title then
            button:click()
            return
        end
    end
    error("no button " .. title)
end
local function entries()
    local list = {}
    for _, child in ipairs(shown.children) do
        if child.getInternalText or child.getOptionData then list[#list + 1] = child end
    end
    return list
end

RR.Windows.start(amy, bowl.id)
eq("a title fits the bowl's name", entries()[1].maxLength, RR.MAX_TITLE)
entries()[1]:type("Car")
entries()[3]:type("Car\nHat")
press("Start")
eq("start", last().command .. last().args.title .. last().args.cap .. #last().args.prizes, "startCar202")
answer(false, { "IGUI_RaffleRouser_BadCap", 20 })
eq("stays open and says why", shown.problem.name, "The tickets per name must be a whole number from 1 to 20.")
press("Start")
answer(true)
eq("closes", shown, nil)

local view = { title = "Car", state = "open", cap = 10, total = 5, sold = true, room = 100,
    entries = { { name = "Jane Doe", count = 5 } }, prizes = { { text = "Car" }, { text = "Hat", ticket = 9 } },
    drawn = { { number = 9, name = "Bob", prize = "Hat" } } }
receive("view", { view = view, bowl = bowl.id, purpose = "add" })
local name, quantity = entries()[1], entries()[2]
local function count()
    for _, child in ipairs(shown.children) do
        if child.name and child.name:find("^Has") then return child.name end
    end
end
eq("no name is offered", name.text, "")
name:type("JANE  doe")
eq("how many it has", count(), "Has 5, can have 5 more.")
quantity:type("3")
press("Add")
eq("asks first", last().command .. last().args.action .. last().args.quantity, "prepareadd3")
eq("nothing started", queued, nil)
answer(false, { "IGUI_RaffleRouser_OverCap", "Jane Doe", 2 })
eq("refused: nothing started", queued, nil)
eq("and why", shown.problem.name, "Jane Doe can have 2 more.")
press("Add")
local request, sentOnce = last().args.request, #sent
press("Add")
eq("a double-click asks once", #sent, sentOnce)
answer(true)
eq("starts", queued.kind .. queued.ticketName .. queued.quantity, "addJANE  doe3")
eq("with the same request ID", queued.request, request)
eq("window is closed", shown, nil)

receive("view", { view = view, bowl = bowl.id, purpose = "remove" })
entries()[1]:type("Bob")
eq("removing shows what it has", count(), "Has 1.")
receive("view", { view = view, bowl = bowl.id, purpose = "edit" })
eq("cap is locked", entries()[1].editable, false)
eq("prizes to edit", entries()[2].text, "Car\nHat")
press("Save")
eq("edit", last().command .. last().args.cap .. last().args.prizes[2], "edit10Hat")

receive("view", { view = view, bowl = bowl.id, purpose = "entries" })
local lines = RR.Windows.entryLines(view)
eq("entries window", table.concat(lines, "|"), "Entries are open.|Tickets in the bowl: 5. Names: 1.|" ..
    "Most tickets per name: 10.|Prizes|    Car|    Hat (awarded to ticket #9)|Drawn tickets|    #9 Bob: Hat|Entries|" ..
    "    Jane Doe: 5")
press("Close")

receive("view", { view = view, bowl = bowl.id, purpose = "draw" })
eq("prizes to draw for", #entries()[1].options, 3)
entries()[1].selected = 2
queued = nil
press("Draw")
local late = last().args.request
T.now = T.now + 6
press("Draw")
eq("asks again if no answer came", #sent, sentOnce + 3)
receive("result", { request = late, ok = true })
eq("an answer that's too late starts nothing", queued, nil)
answer(true)
eq("draws for the first prize", queued.kind .. queued.prize, "draw1")
view.prizes = {}
queued = nil
receive("view", { view = view, bowl = bowl.id, purpose = "draw" })
answer(true)
eq("no prizes: draws at once", queued.kind .. queued.prize, "draw0")
view.prizes = { { text = "Car" } }
receive("view", { view = view, bowl = bowl.id, purpose = "award" })
entries()[2].selected = 2
press("Save")
eq("award", last().command .. last().args.prize .. last().args.ticket, "award19")

-- Canceling: the first button keeps the raffle, and nothing is sent until the other one is pressed.
local sentBefore = #sent
receive("view", { view = view, bowl = bowl.id, purpose = "cancel" })
local warning = {}
for _, child in ipairs(shown.children) do warning[#warning + 1] = child.name end
eq("the warning", table.concat(warning, "|"), "Cancel the raffle \"Car\"?|All entries will be lost. This cannot be " ..
    "undone.|5 ticket(s) will be lost.|")
eq("default choice", shown.buttons[1].title, "Keep Raffle")
shown:onKeyRelease(Keyboard.KEY_RETURN)
eq("Enter keeps it", tostring(shown) .. #sent, "nil" .. sentBefore)
receive("view", { view = view, bowl = bowl.id, purpose = "cancel" })
press("Cancel Raffle")
eq("canceled", last().command, "cancel")

-- Staff
receive("staffList", { raffles = { { id = "R1", title = "Car", state = "drawn", total = 5, account = "bob" } } })
eq("staff line", shown.list.items[1].text, "R1: Car. Drawing. Tickets: 5. Last account: bob")
press("Move to My Bowl")
eq("needs an unused bowl", shown.problem.name, "You need an unused Raffle Bowl to move it to.")
local spare = T.giveBowl(amy)
press("Move to My Bowl")
eq("moves to the unused one", last().command .. last().args.bowl, "staffMove" .. spare.id)
press("Cancel Raffle")
press("Cancel Raffle")
eq("staff cancel", last().command .. last().args.raffle, "staffCancelR1")
receive("staffList", { raffles = {} })
eq("none", shown.problem.name, "There are no raffles.")

-- Announcements -------------------------------------------------------------------------------
-- A chat like vanilla's: it reads what was typed, refuses a command in another tab than its own, and leaves traces.
local say = { name = "say", command = "/say ", tabID = 1 }
local yell = { name = "yell", command = "/yell ", tabID = 1 }
local me = { name = "me", command = "/me ", tabID = 1 }
local said, keysOn = {}, true
doKeyPress = function(doKeyPressed) keysOn = doKeyPressed end
local view = { lastChatCommand = "/faction ", log = { "/faction hi" } }
local chat = { tabs = { { tabID = 0, chatStreams = { say, yell } }, { tabID = 1, chatStreams = {} } }, chatText = view,
    currentTabID = 2, timerMessageSlowMode = 0, timerTextEntry = 0, draftText = "/say Hello, my", textEntry = {} }
function chat.textEntry:setText(text) self.text = text end
local function onCommandEntered(self)
    if self.currentTabID ~= 1 then error("wrong tab") end
    said[#said + 1] = self.textEntry.text
    self.textEntry.text, self.draftText, self.timerTextEntry = "", nil, 20
    self.chatText.lastChatCommand, self.chatText.log = "/say ", { "ours", "/faction hi" }
    doKeyPress(false)
end
function chat:onCommandEntered() onCommandEntered(self) end
ISChat = { focused = false, instance = chat }
amy.halo = {}

eq("generic by default", modOptions.Level.selected, RR.ANNOUNCE_GENERIC)
modOptions.Level.selected = RR.ANNOUNCE_FULL
receive("announce", { kind = "added", title = "Mystery Boxes", name = "John Doe", quantity = 2 })
eq("no /me: an action in speech", said[1], "/say (adds two tickets for John Doe to the Mystery Boxes raffle.)")
eq("only in chat", #amy.halo, 0)
eq("tab, draft, and history are as they were",
    chat.currentTabID .. chat.draftText .. view.lastChatCommand .. #view.log .. chat.textEntry.text,
    "2/say Hello, my/faction 1")
eq("keys still work", tostring(keysOn) .. chat.timerTextEntry, "true0")

chat.tabs[1].chatStreams[3] = me
local function announced(args)
    receive("announce", args)
    T.now = T.now + 1
    triggerEvent("OnTick")
    return said[#said]
end
eq("/me", announced({ kind = "removed", title = "Mystery Boxes", name = "John Doe", quantity = 2 }),
    "/me removes two tickets for John Doe from the Mystery Boxes raffle.")
eq("one ticket", announced({ kind = "added", title = "Car", name = "Jane", quantity = 1 }),
    "/me adds one ticket for Jane to the Car raffle.")
eq("one back", announced({ kind = "removed", title = "Car", name = "Jane", quantity = 1 }),
    "/me removes one ticket for Jane from the Car raffle.")
eq("above ten: digits", announced({ kind = "added", title = "Car", name = "Jane", quantity = 11 }),
    "/me adds 11 tickets for Jane to the Car raffle.")
eq("a draw", announced({ kind = "drawn", title = "Car", name = "Jane", number = 12 }),
    "/me draws ticket #12 from the Car raffle. The winner is Jane!")

-- Without names
modOptions.Level.selected = RR.ANNOUNCE_GENERIC
eq("generic: added", announced({ kind = "added", title = "Car", quantity = 2 }), "/me adds two tickets to the Car raffle.")
eq("generic: one", announced({ kind = "added", title = "Car", quantity = 1 }), "/me adds one ticket to the Car raffle.")
eq("generic: removed", announced({ kind = "removed", title = "Car", quantity = 12 }),
    "/me removes 12 tickets from the Car raffle.")
eq("generic: one back", announced({ kind = "removed", title = "Car", quantity = 1 }),
    "/me removes one ticket from the Car raffle.")
eq("generic: a draw", announced({ kind = "drawn", title = "Car" }), "/me draws one ticket from the Car raffle.")
modOptions.Level.selected = RR.ANNOUNCE_FULL

-- Order and waiting
said = {}
receive("announce", { kind = "drawn", title = "Car", name = "Jane", number = 12, prize = "A car" })
eq("a draw waits for the sound", #said, 0)
receive("announce", { kind = "closed", title = "Hat", total = 3 })
triggerEvent("OnTick")
eq("and what comes after it waits, too", #said, 0)
T.now = T.now + 1
triggerEvent("OnTick")
eq("the draw", said[1], "/me draws ticket #12 from the Car raffle. Jane wins: A car!")
eq("then the rest", said[2], "/me closes entries for the Hat raffle. Tickets in the bowl: 3.")

ISChat.focused = true
receive("announce", { kind = "canceled", title = "Car" })
triggerEvent("OnTick")
eq("not while the player types", #said, 2)
ISChat.focused, chat.timerMessageSlowMode = false, T.now * 1000 + 2000
triggerEvent("OnTick")
eq("nor in slow mode", #said, 2)
T.now = T.now + 2
triggerEvent("OnTick")
eq("then it's sent", said[3], "/me cancels the Car raffle.")
eq("nothing keeps running", #Events.OnTick.list, 0)

-- The options
modOptions.Range.selected = 2
eq("far, without /melong: /me", announced({ kind = "canceled", title = "Car" }), "/me cancels the Car raffle.")
chat.tabs[1].chatStreams[3] = nil
eq("without /me either: a yell", announced({ kind = "canceled", title = "Car" }), "/yell (cancels the Car raffle.)")
chat.tabs[1].chatStreams[3] = me
chat.tabs[1].chatStreams[4] = { name = "melong", command = "/melong ", tabID = 1 }
eq("far", announced({ kind = "canceled", title = "Car" }), "/melong cancels the Car raffle.")

-- The player's level and the server's: the higher one counts.
local function level(player, server)
    modOptions.Level.selected, said = player, {}
    return tostring(announced({ kind = "drawn", title = "Car", name = "Jane", number = 12, prize = "A car",
        forced = server })):gsub("^/melong ", "")
end
local generic = "draws one ticket from the Car raffle."
local full = "draws ticket #12 from the Car raffle. Jane wins: A car!"
for i, expected in ipairs({ "nil", generic, full, generic, generic, full, full, full, full }) do
    local player, server = math.floor((i - 1) / 3) + 1, (i - 1) % 3 + 1
    eq("player's level " .. player .. ", server's " .. server, (level(player, server)), expected)
end
modOptions.Level.selected = RR.ANNOUNCE_FULL
modOptions.Level.element, modOptions.Range.element = { selected = 2 }, { selected = 2 }
modOptions.ResetDefaults()
eq("reset changes the page", modOptions.Level.element.selected .. modOptions.Range.element.selected, "21")
eq("not the saved values", RR.Options.level() .. RR.Options.commands(), "3/melong ")
eq("and turns Apply on", MainOptions.instance.gameOptions.changed, true)
modOptions.Level.selected = RR.ANNOUNCE_FULL

-- The level box's tooltip
MainOptions:addModOptionsPanel()
eq("vanilla builds the page", MainOptions.isBuilt, true)
local function tooltip() return modOptions.Level.element:getOptionTooltip(1) end
eq("tooltip: the minimum", tooltip(), "Minimum set in the sandbox options: None")
SandboxVars.RaffleRouser.ForcedAnnouncements = RR.ANNOUNCE_GENERIC
eq("follows a change", tooltip(), "Minimum set in the sandbox options: Generic actions")
SandboxVars.RaffleRouser.ForcedAnnouncements = nil
T.players[1] = nil
eq("none in the main menu", tooltip(), nil)
T.players[1] = amy

said = {}
receive("announce", { kind = "unknown", forced = 3 })
receive("ended", { title = "Car" })
eq("neither is said", #said, 0)
eq("ended by others: only the holder is told", amy.halo[1], "The Car raffle is canceled.")
onCommandEntered = function() error("another chat mod") end
receive("announce", { kind = "canceled", title = "Car" })
eq("a chat that fails: the player sees it", amy.halo[2], "cancels the Car raffle.")
ISChat = nil
receive("announce", { kind = "canceled", title = "Hat" })
eq("no chat: the same", amy.halo[3], "cancels the Hat raffle.")

triggerEvent("OnGameStart")
triggerEvent("OnTick")
eq("asks whether there are raffles", last().command, "hello")
eq("only once", #Events.OnTick.list, 0)

eq("every text exists", next(T.missing), nil)
T.done()
