-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: the right-click options. The menu goes by what the bowl's mod data says about its raffle. That can be
    out of date, and then the server says so.
]]

require "RaffleRouser/Net"
require "RaffleRouser/Windows"
local RR = RaffleRouser
local Net, Windows = RR.Net, RR.Windows

RR.Menu = RR.Menu or {}
local Menu = RR.Menu

local function text(key, ...)
    return getText("ContextMenu_RaffleRouser_" .. key, ...)
end

local function describe(option, description)
    option.toolTip = ISInventoryPaneContextMenu.addToolTip()
    option.toolTip.description = description
end

local function disable(option, reason)
    option.notAvailable = true
    describe(option, reason)
end

-- code: the bowl's link code, needed for one that the player doesn't carry.
local function openView(player, bowlId, purpose, code)
    Net.send(player, "view", { bowl = bowlId, purpose = purpose, code = code })
end

local function sendForBowl(player, command, bowlId)
    Net.send(player, command, { bowl = bowlId })
end

-- The options for each state of a raffle, for whoever holds the bowl.
local function addHolderOptions(menu, player, bowlId, state)
    local function view(key, purpose)
        return menu:addOption(text(key), player, openView, bowlId, purpose)
    end
    local function command(key, name)
        return menu:addOption(text(key), player, sendForBowl, name, bowlId)
    end
    if state == "open" then
        local add = view("Add", "add")
        local problem = RR.writingProblem(player)
        if problem then disable(add, getText(problem)) end
        view("Remove", "remove")
        view("View", "entries")
        view("Edit", "edit")
        command("Close", "close")
        view("Cancel", "cancel")
        return
    end
    view("Draw", "draw")
    view("View", "entries")
    if state == "drawn" then view("Award", "award") else command("Reopen", "reopen") end
    describe(command("Finish", "finish"), getText("Tooltip_RaffleRouser_Finish"))
end

local function addStaffOption(menu, player)
    menu:addOption(text("Staff"), player, Net.send, "staffList")
end

local function addBowlOptions(playerNum, context, item)
    local player, data = getSpecificPlayer(playerNum), RR.bowlData(item)
    local raffle, id = data and data.raffle, item:getID()
    if RR.findBowl(player, id) then
        if not raffle then
            local start = context:addOption(text("Start"), player, Windows.start, id)
            if not RR.mayStart(player) then disable(start, getText("IGUI_RaffleRouser_MayNotStart")) end
        else
            local option = context:addOption(text("Raffle", data.title), item)
            local menu = context:getNew(context)
            context:addSubMenu(option, menu)
            addHolderOptions(menu, player, id, data.state)
        end
        if RR.isStaff(player) then addStaffOption(context, player) end
    elseif raffle then -- in the loot window: on the ground, in a container, or on a body
        context:addOption(text("ViewOf", data.title), player, openView, id, "entries", data.code)
    end
end

function Menu.onInventory(playerNum, context, items)
    for _, item in ipairs(ISInventoryPane.getActualItems(items)) do
        if RR.isBowl(item) then
            addBowlOptions(playerNum, context, item)
            return -- the options are for one bowl: the first of the selected ones
        end
    end
end

function Menu.onWorld(playerNum, context, worldObjects, test)
    if test or not Net.active then return end
    local player = getSpecificPlayer(playerNum)
    if RR.isStaff(player) then addStaffOption(context, player) end
end

Events.OnFillInventoryObjectContextMenu.Add(Menu.onInventory)
Events.OnFillWorldObjectContextMenu.Add(Menu.onWorld)

return Menu
