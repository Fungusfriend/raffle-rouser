-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
    Raffle-Rouser: raffles as text for the server's file, and back. One record per line, fields separated by tabs.
    Nothing in the file is ever run as code. The last line is END, so a file that was cut off is known as such.
]]

require "RaffleRouser/Raffle"
local RR = RaffleRouser

RR.Codec = RR.Codec or {}
local Codec = RR.Codec

local HEADER, FOOTER, FORMAT = "RAFFLES", "END", 1

local ESCAPES = { ["\\"] = "\\\\", ["\t"] = "\\t", ["\n"] = "\\n", ["\r"] = "\\r" }
local UNESCAPES = { ["\\"] = "\\", t = "\t", n = "\n", r = "\r" }

local function line(...)
    local fields = { ... }
    for i = 1, #fields do fields[i] = tostring(fields[i]):gsub("[\\\t\n\r]", ESCAPES) end
    return table.concat(fields, "\t")
end

local function split(text)
    local fields = {}
    for field in (text .. "\t"):gmatch("([^\t]*)\t") do
        fields[#fields + 1] = field:gsub("\\(.)", UNESCAPES)
    end
    return fields
end

-- state: { world, sequence, nextId, raffles }. Returns a list of lines.
function Codec.encode(state)
    local lines = { line(HEADER, FORMAT, state.world, state.sequence, state.nextId) }
    for _, r in ipairs(state.raffles) do
        lines[#lines + 1] = line("raffle", r.id, r.title, r.state, r.code, r.bowl, r.account, r.cap, r.nextNumber,
            r.activity)
        for _, p in ipairs(r.prizes) do lines[#lines + 1] = line("prize", p.ticket or 0, p.text) end
        for _, t in ipairs(r.tickets) do lines[#lines + 1] = line("ticket", t.number, t.name) end
        for _, t in ipairs(r.drawn) do lines[#lines + 1] = line("drawn", t.number, t.name, t.prize or "") end
        for _, id in ipairs(r.requests) do lines[#lines + 1] = line("request", id) end
    end
    lines[#lines + 1] = FOOTER
    return lines
end

local function number(text)
    return assert(tonumber(text), "not a number")
end

local readers = {
    prize = function(r, f)
        local ticket = number(f[2])
        r.prizes[#r.prizes + 1] = { text = f[3], ticket = ticket ~= 0 and ticket or nil }
    end,
    ticket = function(r, f) r.tickets[#r.tickets + 1] = { number = number(f[2]), name = f[3] } end,
    drawn = function(r, f)
        r.drawn[#r.drawn + 1] = { number = number(f[2]), name = f[3], prize = f[4] ~= "" and f[4] or nil }
    end,
    request = function(r, f) r.requests[#r.requests + 1] = f[2] end,
}

local function decode(lines)
    local head = split(lines[1] or "")
    assert(head[1] == HEADER and number(head[2]) == FORMAT, "not a raffle file")
    assert(lines[#lines] == FOOTER, "the file is cut off")
    local state = { world = head[3], sequence = number(head[4]), nextId = number(head[5]), raffles = {} }
    local raffle
    for i = 2, #lines - 1 do
        local f = split(lines[i])
        if f[1] == "raffle" then
            raffle = {
                id = f[2], title = f[3], state = f[4], code = f[5], bowl = number(f[6]), account = f[7],
                cap = number(f[8]), nextNumber = number(f[9]), activity = number(f[10]),
                prizes = {}, tickets = {}, drawn = {}, requests = {},
            }
            state.raffles[#state.raffles + 1] = raffle
        else
            assert(raffle and readers[f[1]], "unknown line")(raffle, f)
        end
    end
    return state
end

-- Returns the state, or nil and why the lines can't be read.
function Codec.decode(lines)
    local ok, result = pcall(decode, lines)
    if ok then return result end
    return nil, tostring(result)
end

return Codec
