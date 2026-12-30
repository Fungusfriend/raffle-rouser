-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks the sandbox options: sandbox-options.txt, the defaults and limits in Core.lua, and the texts agree, and the
-- Reset to Defaults button works on stubs of the game's three option screens. Run tests/run-tests.ps1.
package.path = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]+$") .. "/?.lua;" .. package.path
local T = require "stubs"
local eq = T.eq
for _, name in ipairs({ "ISUI/AdminPanel/ISServerSandboxOptionsUI", "OptionScreens/SandboxOptions",
    "OptionScreens/ServerSettingsScreen" }) do
    package.preload[name] = function() return true end
end

local function widget(o)
    function o:getX() return self.x end
    function o:setX(x) self.x = x end
    function o:getWidth() return self.width end
    function o:getHeight() return self.height end
    function o:initialise() end
    function o:instantiate() end
    return o
end

-- The options, as the game reads them.
local names, options = {}, { Zombies = { getDefaultValue = function() return 3 end } }
local types = {}
for name, body in T.read("sandbox-options.txt"):gmatch("option RaffleRouser%.(%w+) = (%b{})") do
    local kind, default = body:match("type = (%w+)"), body:match("default = ([^,]*),")
    ---@type any
    local value = tonumber(default) or default
    names[#names + 1], types[name] = "RaffleRouser." .. name, kind
    options["RaffleRouser." .. name] = { getDefaultValue = function() return value end }
    eq(name .. ": default in Core.lua", RaffleRouser and RaffleRouser.DEFAULTS[name] or require("RaffleRouser/Core").DEFAULTS[name],
        value)
    local limits = RaffleRouser.LIMITS[name]
    if kind == "enum" then
        eq(name .. ": choices", tonumber(body:match("numValues = (%d+)")), limits[2])
        for i = 1, limits[2] do
            eq(name .. ": choice " .. i, T.texts["Sandbox_RaffleRouser_" .. name .. "_option" .. i] ~= nil, true)
        end
    elseif kind ~= "string" then
        eq(name .. ": limits", tonumber(body:match("min = ([%d%.]+)")) .. "-" .. tonumber(body:match("max = ([%d%.]+)")),
            limits[1] .. "-" .. limits[2])
    end
    for _, suffix in ipairs({ "", "_tooltip" }) do
        eq(name .. suffix .. ": has a text", T.texts["Sandbox_RaffleRouser_" .. name .. suffix] ~= nil, true)
    end
end
local count = 0
for _ in pairs(RaffleRouser.DEFAULTS) do count = count + 1 end
eq("the same options in both", #names, count)
getSandboxOptions = function()
    return { getOptionByName = function(_, name) return options[name] end }
end

-- A page as the screens build it: a control per option, 30 px a row.
local function page(settingNames)
    local panel = { settingNames = settingNames, controls = {}, children = {}, lines = {},
        scroll = 11 + 30 * #settingNames }
    for _, name in ipairs(settingNames) do
        local control = widget({ x = 300, width = 200, height = 20 })
        if types[name:match("%.(%w+)$")] == "enum" then
            control.isCombobox, control.selected = true, 3
        else
            function control:setText(text) self.text = text end
        end
        panel.controls[name] = control
    end
    function panel:getScrollHeight() return self.scroll end
    function panel:setScrollHeight(h) self.scroll = h end
    function panel:addChild(child) self.children[#self.children + 1] = child end
    function panel:insertNewLineOfButtons(button) self.lines[#self.lines + 1] = button end
    return panel
end
-- Also a heading and a page of the screen's own, which have no options.
local function fill(screen)
    screen.ours, screen.vanilla = page(names), page({ "Zombies" })
    screen.listbox = { items = { { item = { category = {} } }, { item = { page = {}, panel = {} } },
        { item = { page = {}, panel = screen.vanilla } }, { item = { page = {}, panel = screen.ours } } } }
end
ISServerSandboxOptionsUI = { createChildren = fill }
SandboxOptionsScreen = { create = fill }
ServerSettingsScreen = { create = function(self)
    self.pageEdit = {}
    fill(self.pageEdit)
end }
require "RaffleRouser/SandboxReset"

local function check(name, screen)
    local ours = screen.ours
    eq(name .. ": one button", #ours.children, 1)
    eq(name .. ": none on vanilla's page", #screen.vanilla.children, 0)
    local button = ours.children[1]
    eq(name .. ": label", button.title, "Reset to Defaults")
    eq(name .. ": below the options", button.y, 11 + 30 * #names)
    eq(name .. ": page scrolls to it", ours.scroll > button.y + button.height, true)
    eq(name .. ": reached by gamepad", ours.lines[1], button)
    ours.controls[names[#names]].x = 555
    button:prerender()
    eq(name .. ": stays under the last control", button.x .. tostring(button.drawn), "555true")
    button:click()
    local wrong = {}
    for _, full in ipairs(names) do
        local control, value = ours.controls[full], options[full].getDefaultValue()
        if control.isCombobox and control.selected ~= value or not control.isCombobox and control.text ~= tostring(value) then
            wrong[#wrong + 1] = full
        end
    end
    eq(name .. ": all options reset", table.concat(wrong, " "), "")
    eq(name .. ": vanilla's left alone", screen.vanilla.controls.Zombies.text, nil)
end
local screen = {}
ISServerSandboxOptionsUI.createChildren(screen)
check("in game", screen)
screen = {}
SandboxOptionsScreen.create(screen)
check("new game", screen)
screen = {}
ServerSettingsScreen.create(screen)
check("server settings", screen.pageEdit)

T.done()
