-- bitfix/attack_pause_fix.lua       for whoever hosts the game, or plays alone. CHANGES THE BALANCE
--
-- Some attacks have a pause of random length, from 5 to 10 seconds, say. They came near the shortest it can be almost every
-- time. The game draws a length when the pause starts, and keeps it, but whenever the enemy asked whether the pause is
-- over it drew another one, several times a second, and the first that was short enough let the attack through. Now
-- the one that was kept counts, so such attacks come less often. Oppressors, Stingtails, Wardens, dreadnoughts, the
-- Barrage Infector and the Tyrant-Weed's sprouts have such pauses, among others.
--
--   3C30  time since the last >= draw()   ->   time since the last >= what was drawn
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "attack_pause_fix: random pause: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'random pause',
        -- UBTDecorator_RandomCooldown::CalculateRawConditionValue: the time since the last one, and the draw
        'F3 0F 10 B0 ?? ?? ?? ?? 48 8B D3 F3 0F 5C 37 48 8B CE E8 ?? ?? ?? ?? 48 8B 5C 24 40 48 8B 74 24 ' ..
        '48 0F 2F F0 0F 28 74 24 20',
        -- its OnNodeDeactivation: the pause starts, and what is drawn goes to 4 bytes after the time
        '89 03 48 8B 17 E8 ?? ?? ?? ?? 80 63 08 FE 48 8B 74 24 38 F3 0F 11 43 04',
        write = function(ctx, at, start)
            if target(ctx, at + 0x13) ~= target(ctx, start + 6) then return 'not the same draw: NOTHING written' end
            emit(ctx, at + 0xF, 'F3 0F 10 47 04 0F 1F 00')      -- movss xmm0, [rdi+4]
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

return rules('attack_pause_fix', FIXES)
