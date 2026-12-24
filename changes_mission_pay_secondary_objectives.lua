-- bitfix/changes_mission_pay_secondary_objectives.lua
--
-- This one changes what a mission pays, and it pays LESS. With several secondary objectives, one that was done paid the
-- credits of all of them. The game adds up what each of them pays, remembers whether one was done, and then pays the sum.
-- Now it adds up only those that were done:
--
--   BEE2  sum = sum + pays   ->   if (done) sum = sum + pays
--
-- Most missions have one secondary objective, and pay as before. One with Core Corruption, a Lithophage Outbreak or a
-- Secret Secondary has two, and a mod's may have more: there each pays when it was done itself. Every player's own game
-- works out what he gets, so this counts for you alone, whoever hosts.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "changes_mission_pay_secondary_objectives: ...: patched at
--          ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'secondary objectives',
        -- AFSDGameState, the credits of a mission: what a secondary objective pays, up to where its text is let go
        'FF 90 A8 04 00 00 48 8B 9D F8 01 00 00 66 0F 6E 40 18 0F 5B C0 F3 0F 58 C0 F3 0F 58 C7 F3 0F 2D ' ..
        'C0 D1 F8 44 03 E8 48 85 DB 74 2E 8B C6 F0 0F C1 43 08 83 F8 01 75 22 48 8B 03 48 8B CB FF 10',
        write = function(ctx, at)
            emit(ctx, at + 6,
                '48 8B 58 08 49 8B 07 49 8B CF FF 90 50 04 00 00',      -- mov rbx, [rax+8]: the text / call: is it done?
                '44 0A E0 84 C0 74 07 44 03 AD 08 02 00 00 66 90')      -- or r12b, al / if (al) add r13d, [rbp+208h]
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

return rules('changes_mission_pay_secondary_objectives', FIXES)
