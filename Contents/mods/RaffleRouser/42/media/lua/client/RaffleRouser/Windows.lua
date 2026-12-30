-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: its windows. Each is a title, rows of controls from top to bottom, a line for problems, and a row of
    buttons. The server decides what's allowed: the windows only help to fill things in.
]]

require "ISUI/ISCollapsableWindowJoypad"
require "ISUI/ISButton"
require "ISUI/ISComboBox"
require "ISUI/ISLabel"
require "ISUI/ISScrollingListBox"
require "ISUI/ISTextEntryBox"
require "RaffleRouser/Raffle"
require "RaffleRouser/Net"
local RR = RaffleRouser
local Net = RR.Net

RR.Windows = RR.Windows or {}
local Windows = RR.Windows

local PAD = 10
local FONT = UIFont.Small

local function text(key, ...)
    return getText("IGUI_RaffleRouser_" .. key, ...)
end

-- The base window ---------------------------------------------------------------------------

local Window = ISCollapsableWindowJoypad:derive("RaffleRouserWindow")
local open = {} -- one window of each kind per player: kind and player number: window

---@diagnostic disable-next-line: duplicate-set-field
function Window:createChildren()
    ISCollapsableWindowJoypad.createChildren(self)
    self.nextY = self:titleBarHeight() + PAD
end

local function rowHeight()
    return getTextManager():getFontHeight(FONT) + 6
end

function Window:place(control, height)
    control:initialise()
    control:instantiate()
    self:addChild(control)
    self.nextY = self.nextY + height + PAD
    return control
end

function Window:addLabel(label)
    local height = getTextManager():getFontHeight(FONT)
    local control = ISLabel:new(PAD, self.nextY, height, label, 1, 1, 1, 1, FONT, true)
    self:place(control, height - PAD + 4)
    return control
end

function Window:addEntry(label, value, onChange)
    self:addLabel(label)
    local control = ISTextEntryBox:new(value, PAD, self.nextY, self.width - 2 * PAD, rowHeight())
    control.font = FONT
    self:place(control, rowHeight())
    control.target, control.onTextChangeFunction = self, onChange
    self:insertNewLineOfButtons(control)
    return control
end

function Window:addNumber(label, value, onChange)
    local control = self:addEntry(label, tostring(value), onChange)
    control:setOnlyNumbers(true)
    return control
end

function Window:addLines(label, value)
    self:addLabel(label)
    local height = getTextManager():getFontHeight(FONT) * 7 + 6
    local control = ISTextEntryBox:new(value, PAD, self.nextY, self.width - 2 * PAD, height)
    control.font = FONT
    self:place(control, height)
    control:setMultipleLine(true)
    control:setMaxLines(RR.MAX_PRIZES)
    self:insertNewLineOfButtons(control)
    return control
end

function Window:addCombo(label, onChange)
    self:addLabel(label)
    local control = ISComboBox:new(PAD, self.nextY, self.width - 2 * PAD, rowHeight(), self, onChange)
    self:place(control, rowHeight())
    self:insertNewLineOfButtons(control)
    return control
end

function Window:addList(rows)
    local height = rowHeight() * rows
    local control = ISScrollingListBox:new(PAD, self.nextY, self.width - 2 * PAD, height)
    self:place(control, height)
    control:setFont(FONT, 3)
    control.drawBorder = true
    self:insertNewLineOfButtons(control)
    return control
end

-- buttons: a list of { label, function }. The first one is where a gamepad starts.
function Window:addButtons(buttons)
    self.problem = self:addLabel("")
    self.problem:setColor(1, 0.4, 0.4)
    self.nextY = self.nextY + getTextManager():getFontHeight(FONT) + PAD -- room for a second line
    local gap = PAD / 2
    local width = (self.width - 2 * PAD - gap * (#buttons - 1)) / #buttons
    local controls = {}
    for i, button in ipairs(buttons) do
        local control = ISButton:new(PAD + (i - 1) * (width + gap), self.nextY, width, rowHeight() + 4, button[1], self,
            button[2])
        control:initialise()
        control:instantiate()
        self:addChild(control)
        controls[i] = control
    end
    self:insertNewListOfButtons(controls)
    self.nextY = self.nextY + rowHeight() + 4 + PAD
    self:setHeight(self.nextY)
    self.buttons = controls
    return controls
end

function Window:showProblem(problem)
    self.problem:setName(getTextManager():WrapText(FONT, problem or "", self.width - 2 * PAD))
end

-- For Net: closes the window if it worked, and says why if not.
function Window:closeOnSuccess()
    return function(ok, problem)
        if ok then self:close() else self:showProblem(problem) end
    end
end

function Window:close()
    if open[self.slot] == self then open[self.slot] = nil end
    self:setVisible(false)
    self:removeFromUIManager()
    if JoypadState.players[self.playerNum + 1] then
        setJoypadFocus(self.playerNum, getPlayerInventory(self.playerNum))
    end
end

function Window:isKeyConsumed(key)
    return key == Keyboard.KEY_ESCAPE
end

function Window:onKeyRelease(key)
    if key == Keyboard.KEY_ESCAPE then self:close() end
end

function Window:onJoypadDown(button, joypadData)
    if button == Joypad.BButton and not self:isFocusOnControl() then
        self:close()
        return
    end
    ISCollapsableWindowJoypad.onJoypadDown(self, button, joypadData)
end

function Window:onGainJoypadFocus(joypadData)
    ISCollapsableWindowJoypad.onGainJoypadFocus(self, joypadData)
    self:restoreJoypadFocus(joypadData)
end

-- build(window) fills it. kind: a new window takes the place of the player's last one of the same kind.
local function show(player, kind, title, build)
    local playerNum = player:getPlayerNum()
    local slot = kind .. playerNum
    if open[slot] then open[slot]:close() end
    local width = 24 * getTextManager():MeasureStringX(FONT, "M")
    local window = Window:new(0, 0, math.max(400, width), 100)
    window.title, window.player, window.playerNum, window.slot = title, player, playerNum, slot
    window.resizable = false
    window:setWantKeyEvents(true)
    window:initialise()
    window:instantiate()
    build(window)
    local left, top = getPlayerScreenLeft(playerNum), getPlayerScreenTop(playerNum)
    window:setX(math.floor(left + (getPlayerScreenWidth(playerNum) - window.width) / 2))
    window:setY(math.floor(top + math.max(0, (getPlayerScreenHeight(playerNum) - window.height) / 2)))
    window:addToUIManager()
    open[slot] = window
    if JoypadState.players[playerNum + 1] then
        window.joypadIndexY, window.joypadIndex = #window.joypadButtonsY, 1
        setJoypadFocus(playerNum, window)
    end
    return window
end

local function cancelButton()
    return { text("ButtonCancel"), Window.close }
end

-- Starting and editing ----------------------------------------------------------------------

function Windows.start(player, bowl)
    show(player, "start", text("StartTitle"), function(window)
        local title = window:addEntry(text("RaffleName"), "")
        title:setMaxTextLength(RR.MAX_TITLE)
        local most = RR.option("MaxEntryCap")
        local cap = window:addNumber(text("CapPerName", most), most)
        local prizes = window:addLines(text("Prizes"), "")
        window:addButtons({ { text("ButtonStart"), function()
            Net.send(player, "start", { bowl = bowl, title = title:getInternalText(),
                cap = tonumber(cap:getInternalText()), prizes = RR.cleanPrizes(prizes:getInternalText()) },
                window:closeOnSuccess())
        end }, cancelButton() })
        title:focus()
    end)
end

local function prizeLines(view)
    local lines = {}
    for i, prize in ipairs(view.prizes) do lines[i] = prize.text end
    return table.concat(lines, "\n")
end

function Windows.edit(player, view, bowl)
    show(player, "edit", text("EditTitle", view.title), function(window)
        local cap = window:addNumber(text(view.sold and "CapLockedAt" or "CapPerName",
            view.sold and view.cap or RR.option("MaxEntryCap")), view.cap)
        cap:setEditable(not view.sold)
        local prizes = window:addLines(text("Prizes"), prizeLines(view))
        window:addButtons({ { text("ButtonSave"), function()
            Net.send(player, "edit", { bowl = bowl, cap = view.sold and view.cap or tonumber(cap:getInternalText()),
                prizes = RR.cleanPrizes(prizes:getInternalText()) }, window:closeOnSuccess())
        end }, cancelButton() })
    end)
end

-- Tickets -----------------------------------------------------------------------------------

-- The form never offers names. It only says how many tickets the typed one has.
local function tickets(player, view, bowl, action)
    local isAdd = action == "add"
    show(player, "tickets", text(isAdd and "AddTitle" or "RemoveTitle", view.title), function(window)
        local name, count, quantity
        local function update()
            local typed = RR.cleanText(name:getInternalText(), RR.MAX_NAME)
            local has, room = RR.Raffle.roomFor(view, typed)
            local key = typed == "" and "CountEmpty" or isAdd and "CountAdd" or "CountRemove"
            count:setName(text(key, has, room))
        end
        name = window:addEntry(text("TicketName"), "", update)
        name:setMaxTextLength(RR.MAX_NAME)
        count = window:addLabel("")
        window.nextY = window.nextY + PAD
        quantity = window:addNumber(text("Quantity"), 1)
        update()
        window:addButtons({ { text(isAdd and "ButtonAdd" or "ButtonRemove"), function()
            Net.startAction(player, { action = action, bowl = bowl, name = name:getInternalText(),
                quantity = tonumber(quantity:getInternalText()) }, window:closeOnSuccess())
        end }, cancelButton() })
        name:focus()
    end)
end

function Windows.add(player, view, bowl) tickets(player, view, bowl, "add") end
function Windows.remove(player, view, bowl) tickets(player, view, bowl, "remove") end

-- Viewing -----------------------------------------------------------------------------------

local function ticketText(ticket)
    return text("TicketLine", ticket.number, ticket.name)
end

-- The lines of the entries window. Headings have no indent.
function Windows.entryLines(view)
    local lines = { text("State_" .. view.state), text("Total", view.total, #view.entries), text("CapLine", view.cap) }
    local function section(key, list, toText)
        if #list == 0 then return end
        lines[#lines + 1] = text(key)
        for _, item in ipairs(list) do lines[#lines + 1] = "    " .. toText(item) end
    end
    section("PrizesHeading", view.prizes, function(prize)
        return prize.ticket and text("PrizeAwarded", prize.text, prize.ticket) or prize.text
    end)
    section("DrawnHeading", view.drawn, function(ticket)
        return ticket.prize and text("DrawnLine", ticketText(ticket), ticket.prize) or ticketText(ticket)
    end)
    section("EntriesHeading", view.entries, function(entry) return text("EntryLine", entry.name, entry.count) end)
    return lines
end

function Windows.entries(player, view)
    show(player, "entries", text("EntriesTitle", view.title), function(window)
        local list = window:addList(16)
        for _, line in ipairs(Windows.entryLines(view)) do list:addItem(line, nil) end
        window:addButtons({ { text("ButtonClose"), Window.close } })
    end)
end

-- Drawing and prizes ------------------------------------------------------------------------

local function prizeText(prize)
    return prize.ticket and text("PrizeAwarded", prize.text, prize.ticket) or prize.text
end

function Windows.draw(player, view, bowl)
    if #view.prizes == 0 then
        Net.startAction(player, { action = "draw", bowl = bowl, prize = 0 })
        return
    end
    show(player, "draw", text("DrawTitle", view.title), function(window)
        local combo = window:addCombo(text("DrawFor"))
        combo:addOptionWithData(text("NoPrize"), 0)
        for i, prize in ipairs(view.prizes) do combo:addOptionWithData(prizeText(prize), i) end
        combo.selected = 1
        window:addButtons({ { text("ButtonDraw"), function()
            Net.startAction(player, { action = "draw", bowl = bowl, prize = combo:getOptionData(combo.selected) },
                window:closeOnSuccess())
        end }, cancelButton() })
    end)
end

function Windows.award(player, view, bowl)
    show(player, "award", text("AwardTitle", view.title), function(window)
        local prizes = window:addCombo(text("Prize"))
        for i, prize in ipairs(view.prizes) do prizes:addOptionWithData(prizeText(prize), i) end
        prizes.selected = 1
        local ticketsCombo = window:addCombo(text("AwardTo"))
        ticketsCombo:addOptionWithData(text("NotAwarded"), 0)
        for _, ticket in ipairs(view.drawn) do
            ticketsCombo:addOptionWithData(ticketText(ticket), ticket.number)
        end
        ticketsCombo.selected = 1
        window:addButtons({ { text("ButtonSave"), function()
            Net.send(player, "award", { bowl = bowl, prize = prizes:getOptionData(prizes.selected),
                ticket = ticketsCombo:getOptionData(ticketsCombo.selected) }, function(ok, problem)
                if not ok then window:showProblem(problem) end
            end)
        end }, { text("ButtonClose"), Window.close } })
    end)
end

-- What each purpose of a "view" request opens.
Net.onReceive("view", function(args)
    local openFor = { entries = Windows.entries, add = Windows.add, remove = Windows.remove, edit = Windows.edit,
        draw = Windows.draw, award = Windows.award, cancel = Windows.cancel }
    if openFor[args.purpose] then openFor[args.purpose](Net.playerOf(args.request), args.view, args.bowl) end
end)

-- Canceling ---------------------------------------------------------------------------------

-- The first button, where Enter and a gamepad's A go, keeps the raffle.
function Windows.confirmCancel(player, title, total, onConfirm)
    show(player, "confirm", text("CancelTitle"), function(window)
        window:addLabel(text("CancelRaffle", title))
        window:addLabel(text("CancelWarning"))
        window:addLabel(text("CancelCount", total))
        window:addButtons({ { text("ButtonKeep"), Window.close }, { text("ButtonCancelRaffle"), function()
            window:close()
            onConfirm()
        end } })
        window.isKeyConsumed = function(_, key) return key == Keyboard.KEY_ESCAPE or key == Keyboard.KEY_RETURN end
        window.onKeyRelease = function(self, key)
            if key == Keyboard.KEY_ESCAPE or key == Keyboard.KEY_RETURN then self:close() end
        end
    end)
end

function Windows.cancel(player, view, bowl)
    Windows.confirmCancel(player, view.title, view.total, function()
        Net.send(player, "cancel", { bowl = bowl })
    end)
end

-- Staff -------------------------------------------------------------------------------------

local function unusedBowl(player)
    local bowls = player:getInventory():getAllTypeRecurse(RR.BOWL)
    for i = 0, bowls:size() - 1 do
        local data = RR.bowlData(bowls:get(i))
        if not (data and data.raffle) then return bowls:get(i) end
    end
    return nil
end

local function staffButton(label, run)
    return { text(label), function(window)
        local row = window.list.items[window.list.selected]
        if row then run(window, row.item) else window:showProblem(text("PickRaffle")) end
    end }
end

Net.onReceive("staffList", function(args)
    local player = Net.playerOf(args.request)
    show(player, "staff", text("StaffTitle"), function(window)
        local list = window:addList(12)
        window.list = list
        for _, raffle in ipairs(args.raffles) do
            list:addItem(text("StaffLine", raffle.id, raffle.title, text("State_" .. raffle.state), raffle.total,
                raffle.account), raffle)
        end
        local onResult = function(ok, problem)
            if not ok then window:showProblem(problem) end
        end
        window:addButtons({
            staffButton("ButtonView", function(_, raffle)
                Net.send(player, "view", { raffle = raffle.id, purpose = "entries" }, onResult)
            end),
            staffButton("ButtonMove", function(self, raffle)
                local bowl = unusedBowl(player)
                if not bowl then
                    self:showProblem(text("NeedUnusedBowl"))
                    return
                end
                Net.send(player, "staffMove", { raffle = raffle.id, bowl = bowl:getID() }, onResult)
            end),
            staffButton("ButtonCancelRaffle", function(_, raffle)
                Windows.confirmCancel(player, raffle.title, raffle.total, function()
                    Net.send(player, "staffCancel", { raffle = raffle.id }, onResult)
                end)
            end),
            { text("ButtonClose"), Window.close },
        })
        if #args.raffles == 0 then window:showProblem(text("NoRaffles")) end
    end)
end)

return Windows
