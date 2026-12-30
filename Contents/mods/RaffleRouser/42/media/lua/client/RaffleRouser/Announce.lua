-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: announcements. They're ordinary chat messages that the manager's own client sends, so the chat decides
    who gets them: its ranges, garbling, names, and languages apply. The server only tells the manager's client what
    happened, and how much the server forces them to announce. The player's mod options can add to that.

    They're all actions of the manager's character: /me, or /melong for as far as a yell, as picked in the mod options.
    A chat without /melong, such as Total Immersive Chat System, gets /me: a shorter range, but still an action. One
    without either gets /say or /yell, as picked, with the action in parentheses.

    Chat mods replace how a message is sent, but vanilla's chat and those checked (Total Immersive Chat System, RPChat,
    and buffy's roleplay chat) all list their commands in chatStreams and read what was typed in
    ISChat:onCommandEntered. So the message is entered there as if it was typed.
]]

require "RaffleRouser/Net"
local RR = RaffleRouser

RR.Announce = RR.Announce or {}
local Announce = RR.Announce

-- How long a draw's result waits, in ms, so the paper sound comes first.
local DRAW_DELAY = 700
local MAX_NUMBER_WORD = 10

local function numberText(number)
    return number > 1 and number <= MAX_NUMBER_WORD and getText("IGUI_RaffleRouser_Number" .. number) or tostring(number)
end

-- What a manager does, without their name in front: a chat's /me puts it there. Generic announcements have
-- no ticket name.
local actions = {}

-- kind: "Added" or "Removed"
local function ticketsText(kind, a)
    local key = "IGUI_RaffleRouser_Action" .. kind .. (a.quantity == 1 and "One" or "")
    if a.name then return getText(key, a.name, a.title, numberText(a.quantity)) end
    return getText(key .. "Generic", a.title, numberText(a.quantity))
end

function actions.added(a) return ticketsText("Added", a) end
function actions.removed(a) return ticketsText("Removed", a) end

function actions.closed(a)
    return getText("IGUI_RaffleRouser_ActionClosed", a.title, a.total)
end

function actions.drawn(a)
    if not a.name then return getText("IGUI_RaffleRouser_ActionDrawnGeneric", a.title) end
    if a.prize then return getText("IGUI_RaffleRouser_ActionDrawnPrize", a.title, a.number, a.name, a.prize) end
    return getText("IGUI_RaffleRouser_ActionDrawn", a.title, a.number, a.name)
end

function actions.canceled(a)
    return getText("IGUI_RaffleRouser_ActionCanceled", a.title)
end

-- The chat's own entry for a command such as "/me ". Each tab lists the ones that can be used in it.
local function findStream(chat, command)
    for _, tab in ipairs(chat.tabs or {}) do
        for _, stream in ipairs(tab.chatStreams or {}) do
            if stream.command == command then return stream end
        end
    end
    return nil
end

-- Enters a message, and puts back what that changes for the player: the open tab, the command that the next message
-- starts with, the messages that the up arrow brings back, and the draft that Total Immersive Chat System keeps.
local function enter(chat, stream, text)
    local view, tabID, draft, keyTimer = chat.chatText, chat.currentTabID, chat.draftText, chat.timerTextEntry
    local lastCommand, log = view and view.lastChatCommand, view and view.log
    chat.currentTabID = stream.tabID -- a command is refused in another tab than its own
    local ok = pcall(function()
        chat.textEntry:setText(stream.command .. text)
        chat:onCommandEntered()
    end)
    chat.currentTabID, chat.draftText = tabID, draft
    if view then view.lastChatCommand, view.log = lastCommand, log end
    if keyTimer == 0 then -- the chat ignores keys for a moment, for the Enter key that nobody pressed
        chat.timerTextEntry = 0
        doKeyPress(true)
    end
    return ok
end

-- Only the player sees it, above their head.
local function showToPlayer(text)
    local player = getSpecificPlayer(0)
    if player then HaloTextHelper.addText(player, text) end
end

local function send(message)
    local chat = ISChat and ISChat.instance
    if chat then
        local action, speech = RR.Options.commands()
        local stream, text = findStream(chat, action) or findStream(chat, "/me "), message.text
        if not stream then
            stream, text = findStream(chat, speech), getText("IGUI_RaffleRouser_ActionInSpeech", text)
        end
        if stream and enter(chat, stream, text) then return end
    end
    showToPlayer(message.text) -- no chat, as in single player
end

-- Not while the player types, which would take away their text, nor during the server's slow mode, when the chat would
-- drop the message.
local function chatIsBusy()
    local chat = ISChat and ISChat.instance
    if not chat then return false end
    return ISChat.focused == true or (chat.timerMessageSlowMode or 0) > getTimestampMs()
end

local waiting = {} -- list of { text, at }, sent in this order
local isWaiting = false

local function sendWaiting()
    while waiting[1] and waiting[1].at <= getTimestampMs() and not chatIsBusy() do send(table.remove(waiting, 1)) end
    if not waiting[1] and isWaiting then
        isWaiting = false
        Events.OnTick.Remove(sendWaiting)
    end
end

RR.Net.onReceive("announce", function(args)
    local toText = actions[args.kind]
    local level = math.max(args.forced or RR.ANNOUNCE_NONE, RR.Options.level())
    if not toText or level == RR.ANNOUNCE_NONE then return end
    if level == RR.ANNOUNCE_GENERIC then args.name, args.number, args.prize = nil, nil, nil end
    waiting[#waiting + 1] = { text = toText(args),
        at = getTimestampMs() + (args.kind == "drawn" and DRAW_DELAY or 0) }
    if not isWaiting then
        isWaiting = true
        Events.OnTick.Add(sendWaiting)
    end
    sendWaiting()
end)

-- Staff or the server ended a raffle whose bowl this player has.
RR.Net.onReceive("ended", function(args) showToPlayer(getText("IGUI_RaffleRouser_RaffleEnded", args.title)) end)

return Announce
