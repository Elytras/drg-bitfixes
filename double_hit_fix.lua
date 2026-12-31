-- bitfix/double_hit_fix.lua       for whoever hosts the game, or plays alone. CHANGES THE BALANCE
--
-- The needles of the Leadburster, the friendly shredders and the ground spikes of the plague heart are to hurt twice
-- whenever they catch somebody: at once and again right after. That worked only the first time a creature was ever
-- caught by them; every later time the second hit was missing. With this file it comes every time. So the needles (50 a
-- hit) and the shredders (24) do up to twice as much to an enemy that is caught again and again, and the plague heart's
-- spikes infect a dwarf twice as much.
--
-- Whether the second hit is still to come is a mark in the entry that a creature keeps for each effect. The entry stays
-- when the effect has ended, and nobody set the mark again. Now it is set whenever the effect starts anew:
--
--   A4CF  left = after the end ? -1 : duration   ->   the same, in fewer bytes; twice = true
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "double_hit_fix: second hit: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'second hit',
        -- UStatusEffectsComponent::PushActiveStatusEffectInstance: nobody has pushed it yet, or not any more
        '44 39 66 30 0F 85 EF 00 00 00 44 38 67 74 74 05 0F 28 C7 EB 05 F3 0F 10 47 70 F3 0F 11 46 10 F3 ' ..
        '0F 10 46 18 0F 2F C6 44 89 66 14',
        -- UStatusEffectsComponent::TickComponent: where the mark is looked at and taken away
        '42 80 7C 3B 20 00 74 0C 42 C6 44 3B 20 00 41 0F 28 C2 EB 2D',
        write = function(ctx, at)
            emit(ctx, at + 0xA,
                '66 0F 7E F8',                              -- movd eax, xmm7: -1
                '44 38 67 74 75 03 8B 47 70',               -- cmp [rdi+74h], r12b / jne / mov eax, [rdi+70h]: the duration
                '89 46 10 C6 46 20 01 90')                  -- mov [rsi+10h], eax / mov byte [rsi+20h], 1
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

return rules('double_hit_fix', FIXES)
