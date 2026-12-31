-- bitfix/betc_grenades_fix.lua
--
-- BET-C's grenades, when it turns round and fires them to all sides. It fired four times as many as it was meant to.
-- This makes BET-C weaker, so it is a file of its own. Only who hosts (or plays alone) needs it.
--
-- pairs: each grenade was two, in the same place and with the same way to go. The game fires one if BET-C is somebody's
-- friend or enemy, and then one in any case:
--
--   07C9  if (friend or enemy) fire; fire   ->   fire
--
-- rate: they came twice as fast as BET-C's own number for it says, as the time until the next one was counted down in two
-- places each frame. Now one of the two leaves it to the other:
--
--   0B76  wait = wait - time; if (wait <= 0) fire   ->   if (wait <= 0) fire
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have two lines, "betc_grenades_fix: pairs: patched at ..." and
--          "betc_grenades_fix: rate: patched at ...".
--
local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'pairs',
        -- AConvertedRobot::FireGrenade, not at a target: whose it is, and past the first of the two if it is nobody's
        '0F B6 8F 99 06 00 00 33 DB 85 C9 74 09 83 F9 01 0F 85 89 00 00 00 48 8D 55 D7 49 8B CE E8 ?? ?? ?? ??',
        write = function(ctx, at)
            emit(ctx, at + 0xB, '90 90')
            emit(ctx, at + 0x10, '90 E9')                   -- jnz -> jmp, to the same place
        end,
    },
    {
        what = 'rate',
        -- AConvertedRobotController, while it turns: the time until the next grenade
        'F3 0F 10 83 F8 03 00 00 F3 0F 5C C7 0F 2F F0 F3 0F 11 83 F8 03 00 00 0F 82 25 01 00 00 8B 83 C4 03 00 00',
        write = function(ctx, at) emit(ctx, at + 8, '0F 1F 40 00') end,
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

return rules('betc_grenades_fix', FIXES)
