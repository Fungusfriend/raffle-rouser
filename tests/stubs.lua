-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Stand-ins for the parts of the game's API that the mod uses, shared by the test files. They only show what the mod
-- does with what the game returns, not that the game returns it: TESTING.md covers that.
local root = arg[1]
package.path = root .. "/shared/?.lua;" .. root .. "/server/?.lua;" .. root .. "/client/?.lua;" .. package.path

local T = { count = 0, fails = 0 }

function T.eq(name, got, want)
    T.count = T.count + 1
    if got == want then
        print("ok   " .. name)
    else
        T.fails = T.fails + 1
        print("FAIL " .. name .. ": got " .. tostring(got) .. ", want " .. tostring(want))
    end
end

function T.done()
    print(string.format("%d/%d passed", T.count - T.fails, T.count))
    os.exit(T.fails == 0 and 0 or 1)
end

T.mediaFolder = root .. "/.."
function T.read(path)
    local file = assert(io.open(T.mediaFolder .. "/" .. path, "rb"))
    local text = file:read("*a")
    file:close()
    return text
end

-- The mod's English texts, formatted as the game does it (%1 is the first argument, %% a percent sign).
local texts = {}
for _, name in ipairs({ "ContextMenu", "IG_UI", "Tooltip", "UI", "Sandbox" }) do
    for key, text in T.read("lua/shared/Translate/EN/" .. name .. ".json"):gmatch('"([%w_%.]+)"%s*:%s*"([^\r\n]*)"') do
        texts[key] = text:gsub('\\"', '"')
    end
end
T.texts = texts
T.missing = {}
getText = function(key, ...)
    local args = { ... }
    if not texts[key] and key:find("RaffleRouser", 1, true) then T.missing[key] = true end
    local text = (texts[key] or key):gsub("%%(.)", function(c)
        if c == "%" then return "%" end
        return tostring(args[tonumber(c)])
    end)
    return text
end

-- Which side runs the code. Tests change these.
T.server, T.client = true, false
isServer = function() return T.server end
isClient = function() return T.client end

SandboxVars = { RaffleRouser = {} }

Events = setmetatable({}, { __index = function(events, name)
    local list = {}
    local event = { list = list }
    function event.Add(f) list[#list + 1] = f end
    function event.Remove(f)
        for i, other in ipairs(list) do
            if other == f then
                table.remove(list, i)
                return
            end
        end
    end
    rawset(events, name, event)
    return event
end })
triggerEvent = function(event, ...)
    local copy = {}
    for i, f in ipairs(Events[event].list) do copy[i] = f end
    for _, f in ipairs(copy) do f(...) end
end

T.now = 1000000
getTimestamp = function() return T.now end
getTimestampMs = function() return T.now * 1000 end
local lastId = 0
getRandomUUID = function()
    lastId = lastId + 1
    return "uuid-" .. lastId
end
ZombRand = function(max) return math.random(0, max - 1) end

T.log = {}
writeLog = function(loggerName, logs) T.log[#T.log + 1] = logs end
function T.logHas(text)
    for _, line in ipairs(T.log) do
        if line:find(text, 1, true) then return true end
    end
    return false
end

Capability = { AddItem = "AddItem" }
ItemTag = { BOWL = "bowl", WRITE = "write", PEN = "pen", PENCIL = "pencil", BLUE_PEN = "bluepen", RED_PEN = "redpen",
    GREEN_PEN = "greenpen" }
CharacterTrait = { ILLITERATE = "illiterate" }

-- Java lists count from 0.
function T.list(items)
    return {
        size = function() return #items end,
        get = function(_, i) return items[i + 1] end,
    }
end

-- Items and containers ------------------------------------------------------------------------
local displayNames = { ["Base.Bowl"] = "Bowl", ["Base.ClayBowl"] = "Ceramic Bowl",
    ["RaffleRouser.RaffleBowl"] = "Raffle Bowl", ["RaffleRouser.RaffleWinner"] = "Raffle Winner" }
local itemId = 100
-- Item types with the game's tag for bowls. A mod's wooden one is made up, and so is its tagged food.
T.bowlTypes = { ["Base.Bowl"] = true, ["Base.ClayBowl"] = true, ["OtherMod.WoodenBowl"] = true,
    ["OtherMod.BowlOfNuts"] = true }
getScriptManager = function()
    return { getItem = function(_, name)
        return (T.bowlTypes[name] or displayNames[name]) and { hasTag = function(_, itemTag)
            return itemTag == ItemTag.BOWL and T.bowlTypes[name] == true
        end } or nil
    end }
end

---@return any
instanceItem = function(fullType)
    itemId = itemId + 1
    local item = { fullType = fullType, id = itemId, modData = {}, name = displayNames[fullType] or fullType, tags = {},
        condition = 10 }
    function item:getFullType() return self.fullType end
    function item:getID() return self.id end
    function item:getModData() return self.modData end
    function item:getName() return self.name end
    function item:getDisplayName() return self.name end
    function item:setName(name) self.name = name end
    function item:isCustomName() return self.custom == true end
    function item:setCustomName(custom) self.custom = custom end
    function item:getScriptItem()
        return { getDisplayName = function() return displayNames[fullType] or fullType end }
    end
    function item:setTooltip(text) self.modData.Tooltip = text end
    function item:getContainer() return self.container end
    function item:getWorldItem() return self.worldItem end
    function item:getFluidContainer() return self.fluid end
    function item:hasTag(itemTag) return itemTag == ItemTag.BOWL and T.bowlTypes[fullType] == true end
    function item:isFood() return fullType == "OtherMod.BowlOfNuts" end
    function item:getCondition() return self.condition end
    function item:setConditionNoSound(condition) self.condition = math.min(condition, 10) end
    return item
end

T.sentItems, T.synced = {}, {}
local function newInventory()
    local inventory = { items = {}, capacity = 1000 }
    function inventory:AddItem(item)
        self.items[#self.items + 1] = item
        item.container = self
        return item
    end
    function inventory:Remove(item)
        for i, other in ipairs(self.items) do
            if other == item then table.remove(self.items, i) end
        end
        item.container = nil
    end
    function inventory:getItemWithIDRecursiv(id)
        for _, item in ipairs(self.items) do
            if item.id == id then return item end
            local inside = item.inside and item.inside:getItemWithIDRecursiv(id)
            if inside then return inside end
        end
        return nil
    end
    local function collect(from, fullType, found)
        for _, item in ipairs(from.items) do
            if item.fullType == fullType then found[#found + 1] = item end
            if item.inside then collect(item.inside, fullType, found) end
        end
        return found
    end
    function inventory:getAllTypeRecurse(fullType) return T.list(collect(self, fullType, {})) end
    function inventory:containsTagRecurse(tag)
        for _, item in ipairs(self.items) do
            if item.tags[tag] then return true end
        end
        return false
    end
    function inventory:getCapacityWeight() return #self.items end
    function inventory:getEffectiveCapacity(character) return self.capacity end
    function inventory:countOf(fullType) return #collect(self, fullType, {}) end
    return inventory
end
T.newInventory = newInventory

-- What syncItemFields brings to the other side: the name only with the custom flag on, mod data only if there is any.
syncItemFields = function(player, item)
    local copy = T.synced[item.id] or { name = displayNames[item.fullType] }
    if item.custom then copy.name = item.name end
    copy.custom = item.custom
    if next(item.modData) then copy.modData = item.modData end
    T.synced[item.id] = copy
end
sendAddItemToContainer = function(container, item) T.sentItems[#T.sentItems + 1] = item end
sendRemoveItemFromContainer = function(container, item) end

-- Players -------------------------------------------------------------------------------------
T.players, T.ground = {}, {}

function T.newPlayer(username, x, y, staff)
    local player = { username = username, x = x or 0, y = y or 0, inventory = newInventory(), traits = {}, sounds = {},
        halo = {}, num = 0 }
    function player:getUsername() return self.username end
    function player:getX() return self.x end
    function player:getY() return self.y end
    function player:getZ() return 0 end
    function player:getInventory() return self.inventory end
    function player:getPlayerNum() return self.num end
    function player:removeFromHands(item) end
    function player:isDead() return false end
    function player:hasTrait(trait) return self.traits[trait] == true end
    function player:tooDarkToRead() return self.dark == true end
    function player:isTimedActionInstant() return false end
    function player:getRole()
        return { hasCapability = function(_, capability) return staff == true and capability == Capability.AddItem end }
    end
    function player:getVehicle() return self.vehicle end
    function player:getCurrentSquare()
        return { AddWorldInventoryItem = function(_, item, dx, dy, dz) T.ground[#T.ground + 1] = item end }
    end
    function player:playSound(name)
        self.sounds[#self.sounds + 1] = name
        self.playing = #self.sounds
        return #self.sounds
    end
    function player:stopOrTriggerSound(sound)
        self.sounds[#self.sounds + 1] = "stop"
        self.playing = nil
    end
    function player:getEmitter()
        return { isPlaying = function(_, sound) return self.playing == sound end }
    end
    T.players[#T.players + 1] = player
    return player
end

function T.giveBowl(player)
    return player.inventory:AddItem(instanceItem("RaffleRouser.RaffleBowl"))
end

function T.givePen(player)
    local pen = instanceItem("Base.Pen")
    pen.tags.write = true
    return player.inventory:AddItem(pen)
end

getOnlinePlayers = function() return T.list(T.players) end
getNumActivePlayers = function() return #T.players end
getSpecificPlayer = function(player) return T.players[player + 1] end
HaloTextHelper = {
    addText = function(player, text) player.halo[#player.halo + 1] = text end,
    addBadText = function(player, text) player.halo[#player.halo + 1] = "bad: " .. text end,
}

-- What the server sent: list of { player, command, args }.
T.sent = {}
sendServerCommand = function(player, module, command, args)
    T.sent[#T.sent + 1] = { player = player, command = command, args = args }
end
---@return any
function T.lastTo(player, command)
    for i = #T.sent, 1, -1 do
        if T.sent[i].player == player and T.sent[i].command == command then return T.sent[i].args end
    end
    return nil
end

package.preload["OptionScreens/MainOptions"] = function() return true end -- vanilla's options screen

-- Classes that several test files need ----------------------------------------------------------
T.calls = {}
package.preload["TimedActions/ISBaseTimedAction"] = function() return true end
ISBaseTimedAction = {}
function ISBaseTimedAction:derive(name)
    return setmetatable({ Type = name, SuperType = "ISBaseTimedAction" }, { __index = self })
end
---@return any
function ISBaseTimedAction:new(character)
    local o = setmetatable({}, self)
    self.__index = self
    o.character = character
    return o
end
function ISBaseTimedAction:stop() T.calls[#T.calls + 1] = "base stop" end
function ISBaseTimedAction:perform() T.calls[#T.calls + 1] = "base perform" end
function ISBaseTimedAction:setActionAnim(action, displayItemModels) self.anim = action end
function ISBaseTimedAction:setOverrideHandModels(primaryHand, secondaryHand, resetModel) end

package.preload["ISUI/ISButton"] = function() return true end
ISButton = { prerender = function(self) self.drawn = true end }
function ISButton:new(x, y, width, height, title, clicktarget, onclick)
    local o = { x = x, y = y, width = width, height = height, title = title }
    function o:initialise() end
    function o:instantiate() end
    function o:getX() return self.x end
    function o:setX(newX) self.x = newX end
    function o:getHeight() return self.height end
    function o:setWidthToTitle(minWidth) self.width = math.max(minWidth, 90) end
    function o:click() onclick(clicktarget, self) end
    return o
end

-- Files and global mod data -------------------------------------------------------------------
T.files, T.globalModData = {}, {}
getServerName = function() return "test server" end
getWorld = function() return { getWorld = function() return "save" end } end
ModData = { getOrCreate = function(tag)
    T.globalModData[tag] = T.globalModData[tag] or {}
    return T.globalModData[tag]
end }
getModStorage = function()
    return {
        writer = function(_, name)
            local lines = {}
            T.files[name] = lines
            return {
                writeln = function(_, line)
                    if T.stopWritingAfter and #lines >= T.stopWritingAfter then error("server stopped") end
                    lines[#lines + 1] = line
                end,
                close = function() end,
            }
        end,
        reader = function(_, name)
            if not T.files[name] then return nil end
            local at = 0
            return {
                readLine = function()
                    at = at + 1
                    return T.files[name][at]
                end,
                close = function() end,
            }
        end,
    }
end

return T
