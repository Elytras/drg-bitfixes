-- bitfix/time_zone_fix.lua
--
-- Two things that go by the clock and get the time zone wrong. Only what you see yourself changes.
--
-- event sign: the end of an event, on the sign in the space rig, is up to a day off. The time comes in UTC and is
-- made local by the difference between the two clocks, but that was taken off instead of added. It was also only the
-- difference of the two hours of the day, which is 23 hours wrong around midnight and drops a zone's half hours.
-- Now: UTC, then local time, their difference in whole minutes, added to the end.
--
--   9853  local = FDateTime::Now()      ->  utc = FDateTime::UtcNow()
--   9858  Hour(local), Hour(utc)        ->  minutes = (FDateTime::Now() - utc + half a minute) / a minute
--   98EE  end -= hours                  ->  end += minutes
--
-- trade terminal: its news hang on the seconds since 1970, which were counted to local time. So they differed from
-- one time zone to the next, and jumped when the clocks change. Now they are counted to UTC:
--
--   5F5B  call FDateTime::Now           ->  call FDateTime::UtcNow
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "time_zone_fix: ...: patched at ..." for each of the two.

local emit, target      -- both at the end of the file

-- The function that reads an event's end from its text and makes it local, from where the text was good to its end
local EVENT_END =
    '48 89 6C 24 60 48 8D 4C 24 50 48 89 74 24 30 E8 ?? ?? ?? ?? 48 BD 00 68 C4 61 08 00 00 00 48 BE ' ..
    'AB AA AA AA AA AA AA 2A 48 8B 00 48 99 48 F7 FD 48 8B D8 48 8B C6 48 F7 EB 48 C1 FA 02 48 8B CA ' ..
    '48 C1 E9 3F 48 03 D1 48 8D 0C 52 48 C1 E1 03 48 2B D9 48 8D 4C 24 58 E8 ?? ?? ?? ?? 45 33 C9 48 ' ..
    '8B 00 48 99 48 F7 FD 4C 8B C0 48 8B C6 49 F7 E8 33 C0 48 C1 FA 02 48 8B CA 89 44 24 28 48 C1 E9 ' ..
    '3F 48 03 D1 89 44 24 20 48 8D 0C 52 33 D2 48 C1 E1 03 4C 2B C1 48 8D 4C 24 50 41 2B D8 44 8B C3 ' ..
    'E8 ?? ?? ?? ?? 48 8B 44 24 50 48 29 07 48 8B 74 24 30 48 8B 6C 24 60 48 83 C4 38 5F 5B C3'

local FIXES = {
    {
        what = 'trade terminal',
        -- The seconds since 1970, up to the date they start from
        '40 53 48 83 EC 40 48 8D 4C 24 50 E8 ?? ?? ?? ?? 48 8B D8 48 8D 4C 24 58 33 C0 41 B9 01 00 00 00 ' ..
        '89 44 24 38 BA B2 07 00 00 89 44 24 30 45 8B C1 89 44 24 28 89 44 24 20 E8 ?? ?? ?? ??',
        EVENT_END,
        write = function(ctx, seconds, event)
            emit(ctx, seconds + 0xC, target(ctx, event + 0x58))
        end,
    },
    {
        what = 'event sign',
        EVENT_END,
        write = function(ctx, at)
            local now, utc_now = target(ctx, at + 0x10), target(ctx, at + 0x58)
            emit(ctx, at + 5, '48 8D 4C 24 58')                                 -- lea rcx, [rsp+58h]
            emit(ctx, at + 0xF,
                'E8', utc_now, '48 8B 18 48 8D 4C 24 50 ',                      -- mov rbx, [rax] / lea rcx, [rsp+50h]
                'E8', now, '48 8B 00 48 2B C3 ',                                -- mov rax, [rax] / sub rax, rbx
                -- A zone west of UTC gives a negative difference, and the division rounds down only above zero:
                -- so a day is added before, and its 1440 minutes are taken off after.
                '48 B9 00 63 4B 3C C9 00 00 00 48 03 C1 ',                      -- mov rcx, 24 h 30 s / add rax, rcx
                '33 D2 B9 00 46 C3 23 48 F7 F1 ',                               -- xor edx, edx / mov ecx, 1 min / div rcx
                '48 2D A0 05 00 00 48 0F AF C1 48 01 07 ',                      -- sub rax, 1440 / imul / add [rdi], rax
                'E9', at + 0xAD)                                                -- jmp to where rsi and rbp are restored
        end,
    },
}

-- From here on the same in every script that has it.
--
-- A fix lists its patterns, each of which has to match exactly once, and writes what it changes where they matched.
-- The last rule matches the exe's own header: it always runs, after the others, so a fix whose code is not there
-- gets its line in bitfix.txt too.

-- Plain bytes are hex. A number is an address, written as the rel32 that leads there. Gives the address after it.
function emit(ctx, at, ...)
    for _, part in ipairs { ... } do
        if type(part) == 'number' then
            local distance = part - (at + 4)
            for i = 0, 3 do ctx[at + i] = distance >> 8 * i & 0xFF end
            at = at + 4
        else
            for byte in part:gmatch '%x%x' do
                ctx[at] = tonumber(byte, 16)
                at = at + 1
            end
        end
    end
    return at
end

-- Where the rel32 at an address leads.
function target(ctx, at)
    local distance = ctx[at] | ctx[at + 1] << 8 | ctx[at + 2] << 16 | ctx[at + 3] << 24
    return at + 4 + (distance ~ 0x80000000) - 0x80000000
end

local function holds(ctx, at, pattern)
    for byte in pattern:gmatch '%S+' do
        if byte ~= '??' and ctx[at] ~= tonumber(byte, 16) then return false end
        at = at + 1
    end
    return true
end

local function rules(name, fixes)
    local out = {}
    for _, fix in ipairs(fixes) do
        fix.at = {}
        for i, pattern in ipairs(fix) do
            fix.at[i] = {}
            out[#out + 1] = { pattern = pattern, match = function(ctx) table.insert(fix.at[i], ctx:address()) end }
        end
    end
    local function apply(ctx, fix)
        local at = {}
        for i, pattern in ipairs(fix) do
            at[i] = fix.at[i][1]
            if #fix.at[i] ~= 1 then
                return ('pattern %d matched %d times, not once: NOTHING written'):format(i, #fix.at[i])
            elseif not holds(ctx, at[i], pattern) then
                return ('another patch has changed the code at %X: NOTHING written'):format(at[i])
            end
        end
        return fix.write(ctx, table.unpack(at)) or ('patched at %X'):format(at[1])
    end
    out[#out + 1] = {
        pattern = '4D 5A 90 00 03 00 00 00 04 00 00 00 FF FF 00 00',
        match = function(ctx)
            if ctx:index() > 0 then return end
            for _, fix in ipairs(fixes) do print(('%s: %s: %s'):format(name, fix.what, apply(ctx, fix))) end
        end,
    }
    return out
end

return rules('time_zone_fix', FIXES)
