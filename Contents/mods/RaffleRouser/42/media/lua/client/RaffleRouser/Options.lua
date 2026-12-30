-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: each player's own options (Options > Mods), saved on their machine in ModOptions.ini: how much their
    character announces of what they do in raffles, if it's more than the server forces, and how far that reaches.
]]

require "OptionScreens/MainOptions"
require "RaffleRouser/Core"
local RR = RaffleRouser

RR.Options = RR.Options or {}
local Options = RR.Options

local NEAR, FAR = 1, 2 -- positions in the combo box
local DEFAULT_LEVEL, DEFAULT_RANGE = RR.ANNOUNCE_GENERIC, NEAR

-- By level (RR.ANNOUNCE_...)
local LEVEL_TEXTS = { "UI_RaffleRouser_LevelNone", "UI_RaffleRouser_LevelGeneric", "UI_RaffleRouser_LevelFull" }

local level, range

-- Changes the page's controls, not the saved values, so Apply saves the defaults and Cancel drops them.
local function resetToDefaults()
    if not level.element or not range.element then return end
    level.element.selected, range.element.selected = DEFAULT_LEVEL, DEFAULT_RANGE
    local gameOptions = MainOptions and MainOptions.instance and MainOptions.instance.gameOptions
    if gameOptions then
        gameOptions:onChange(level)
        gameOptions:onChange(range)
    end
end

if PZAPI and PZAPI.ModOptions then
    local options = PZAPI.ModOptions:create(RR.ID, "UI_RaffleRouser_Options")
    -- Descriptions, since the page never shows the tooltip given to addComboBox
    level = options:addComboBox("Level", "UI_RaffleRouser_Level")
    for i, name in ipairs(LEVEL_TEXTS) do level:addItem(name, i == DEFAULT_LEVEL) end
    options:addDescription("UI_RaffleRouser_Level_help")
    range = options:addComboBox("Range", "UI_RaffleRouser_Range")
    range:addItem("UI_RaffleRouser_RangeNear", DEFAULT_RANGE == NEAR)
    range:addItem("UI_RaffleRouser_RangeFar", DEFAULT_RANGE == FAR)
    options:addDescription("UI_RaffleRouser_Range_help")
    options:addButton("ResetDefaults", "UI_RaffleRouser_ResetDefaults", "UI_RaffleRouser_ResetDefaults_tooltip",
        resetToDefaults)

    -- The game reads ModOptions.ini when it builds its Options screen. Read it again once every mod has registered its
    -- options, so the saved value applies before that screen is opened.
    Events.OnGameStart.Add(function() pcall(PZAPI.ModOptions.load, PZAPI.ModOptions) end)

    -- The level box's tooltip: the least that the sandbox options force. The box asks for it while the mouse is over
    -- it, so it's always the current one. In the main menu there's no game to take it from, so there's no tooltip.
    local function minimumText()
        if not getSpecificPlayer(0) then return nil end
        return getText("UI_RaffleRouser_Level_minimum", getText(LEVEL_TEXTS[RR.option("ForcedAnnouncements")]))
    end

    -- The page is built for the main menu and again when a game starts, each time with new controls.
    local buildModsPage = MainOptions.addModOptionsPanel
    ---@diagnostic disable-next-line: duplicate-set-field
    function MainOptions:addModOptionsPanel()
        buildModsPage(self)
        if level.element then level.element.getOptionTooltip = function(box, index) return minimumText() end end
    end
end

-- How much the player wants to announce (RR.ANNOUNCE_...).
function Options.level()
    return level and level:getValue() or DEFAULT_LEVEL
end

-- The chat commands, as chats list them: for an action, and for speech that reaches as far, for a chat
-- without actions.
function Options.commands()
    if range and range:getValue() == FAR then return "/melong ", "/yell " end
    return "/me ", "/say "
end

return Options
