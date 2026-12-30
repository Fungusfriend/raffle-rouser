-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks the texts: every key that the code uses exists, every refusal has a text, and percent signs are written as the
-- game wants them. The game formats every text (Translator.getText, build 27379912): %1 to %9 are its arguments, and a
-- percent sign to show has to be written %%. Run tests/run-tests.ps1.
package.path = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]+$") .. "/?.lua;" .. package.path
local T = require "stubs"
local eq = T.eq

local function percentsAreFine(text)
    return text:gsub("%%%%", ""):gsub("%%%d", ""):find("%", 1, true) == nil
end
for _, text in ipairs({ "Etch", "%1 of %2", "Chance (%%)" }) do eq("fine: " .. text, percentsAreFine(text), true) end
for _, text in ipairs({ "Chance (%)", "75% or lower" }) do eq("not fine: " .. text, percentsAreFine(text), false) end

local texts = {}
for _, name in ipairs({ "ContextMenu", "IG_UI", "ItemName", "Recipes", "Sandbox", "Tooltip", "UI" }) do
    local found = 0
    for key, text in T.read("lua/shared/Translate/EN/" .. name .. ".json"):gmatch('"([%w_%.]+)"%s*:%s*"([^\r\n]*)"') do
        found = found + 1
        if texts[key] then eq(key .. ": only once", true, false) end
        texts[key] = text
        if not percentsAreFine(text) then eq(key .. ": write a percent sign as %%", false, true) end
    end
    eq(name .. ".json has texts", found > 0, true)
end

-- The keys in the code: whole ones, and those built by a file's own text() or no().
local used, missing = {}, {}
local function use(key)
    used[key] = true
    if not texts[key] then missing[#missing + 1] = key end
end
local files = { "shared/RaffleRouser/Core", "shared/RaffleRouser/Raffle", "shared/TimedActions/RaffleRouserAction",
    "server/RaffleRouser/Bowls", "server/RaffleRouser/Server", "client/RaffleRouser/Announce",
    "client/RaffleRouser/Menu", "client/RaffleRouser/Options", "client/RaffleRouser/SandboxReset",
    "client/RaffleRouser/Windows" }
for _, file in ipairs(files) do
    local code = T.read("lua/" .. file .. ".lua")
    for key in code:gmatch('"([%a]+_RaffleRouser_[%w_]*%w)"') do
        -- The starts of the number words and ticket actions, checked below
        if key ~= "IGUI_RaffleRouser_Number" and key ~= "IGUI_RaffleRouser_Action" then use(key) end
    end
    for key in code:gmatch('[^%w]no%("(%w+)"') do use("IGUI_RaffleRouser_" .. key) end
    if file:find("Windows", 1, true) then
        for call in code:gmatch("[^%w]text(%b())") do
            for key in call:gsub("RR%.option%b()", ""):gmatch('"(%u%w+)"') do use("IGUI_RaffleRouser_" .. key) end
        end
        for key in code:gmatch('staffButton%("(%w+)"') do use("IGUI_RaffleRouser_" .. key) end
        for key in code:gmatch('section%("(%w+)"') do use("IGUI_RaffleRouser_" .. key) end
        for key in code:gmatch('"(Count%w+)"') do use("IGUI_RaffleRouser_" .. key) end
    elseif file:find("Menu", 1, true) then
        for _, call in ipairs({ "text", "view", "command" }) do
            for key in code:gmatch("[^%w]" .. call .. '%("(%u%w+)"') do use("ContextMenu_RaffleRouser_" .. key) end
        end
    end
end
for number = 2, 10 do use("IGUI_RaffleRouser_Number" .. number) end
for _, kind in ipairs({ "Added", "Removed" }) do
    for _, rest in ipairs({ "", "One", "Generic", "OneGeneric" }) do use("IGUI_RaffleRouser_Action" .. kind .. rest) end
end
for _, state in ipairs({ "open", "closed", "drawn" }) do use("IGUI_RaffleRouser_State_" .. state) end
eq("missing texts", table.concat(missing, " "), "")
local unused = {}
for key in pairs(texts) do
    if (key:find("^IGUI_") or key:find("^ContextMenu_") or key:find("^UI_")) and not used[key] then
        unused[#unused + 1] = key
    end
end
eq("unused texts", table.concat(unused, " "), "")

-- Items, recipes, and the tooltip in the script.
local script = T.read("scripts/RaffleRouser.txt")
for item in script:gmatch("item (%a+)%s*{") do eq("name of " .. item, texts["RaffleRouser." .. item] ~= nil, true) end
for recipe in script:gmatch("craftRecipe (%a+)%s*{") do eq("name of " .. recipe, texts[recipe] ~= nil, true) end
eq("tooltip", texts[script:match("Tooltip = ([%w_]+)")] ~= nil, true)
eq("the bowl can't hold or be used as food", script:find("FluidContainer%s*{") or script:find("Tags = [^\n]*base:bowl"), nil)
eq("any bowl will do", script:find("tags[base:bowl] mode:destroy flags[ItemCount]", 1, true) ~= nil, true)

T.done()
