-- bitfix/mission_placement_fix.lua       for whoever hosts the game, or plays alone
--
-- Five slips in where the game puts a mission's things when it makes a cave. Each is a byte or a few, and each works
-- without the others. Never is more placed than the mission orders.
--
-- crystals and mule legs: the resonance crystals of a Deep Scan and the legs of a broken Mini-MULE only came to stand
-- where another place had been refused before, so some could be missing and others sat close together. The test whether
-- something else is in the way was read the wrong way round: a free place was refused, but from then on counted as
-- taken, and a place that touches such a one was accepted.
--
--   0B78  test al, al (free?) / jnz refuse       ->   jz refuse
--
-- second try for mule legs: the legs of a mule get up to 25 searches, until one has placed any. But a search that found
-- no place at all counted as done, with every leg placed. Now it counts as none placed, also in the game's statistics:
--
--   947E  xor al, al (no place)                  ->   xor eax, eax
--   55FD  jz 562B (keeps the number wanted)      ->   jz 5628 (mov r12d, eax: none)
--
-- liquid morkite well (in a deep dive): the first eight of ten searches took any place, and only the last two looked
-- whether the well fits there. Now the first eight look, and the last two take any if none of them found one:
--
--   20CE  cmp eax, 2 (searches left) / jg take   ->   jle take
--
-- black box (in a deep dive): the first eight of ten searches look whether it fits, but the last two threw away every
-- place they found. Now all ten look:
--
--   3F86  cmp r14d, 2 / jbe next place           ->   the jbe is gone
--
-- drop pod repairs (Salvage Operation): the points where the wreck is repaired are to be rather at its own height than
-- far above or below. But the limits for that, 0.1 and 1, were the wrong way round: every height was as likely as any.
--
--   3998  comiss xmm3 (1), xmm0 / ja / minss xmm0, [0.1]   ->   maxss xmm0, [0.1]
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "mission_placement_fix: ...: patched at ..." for each of
--          the five.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'crystals and mule legs',
        -- Puts one gem of a kind at a place, from the question for its placement component on
        '48 85 F6 74 37 48 8B CF E8 ?? ?? ?? ?? 48 8B D0 4D 8B C6 48 8B CE E8 ?? ?? ?? ?? 84 C0 0F 84 ?? ' ..
        '?? ?? ?? 41 B1 01 4D 8B C6 48 8B D7 48 8B CE E8 ?? ?? ?? ?? 84 C0 0F 85 ?? ?? ?? ?? 48 8D 4C 24 ' ..
        '60 E8 ?? ?? ?? ??',
        write = function(ctx, at) ctx[at + 0x37] = 0x84 end,
    },
    {
        what = 'second try for mule legs',
        -- The search for places around a point: what it does when it has found none
        '4C 8D 8B B0 00 00 00 48 8D 44 24 48 4C 8D 45 18 48 89 44 24 20 48 8D 4D 88 E8 ?? ?? ?? ?? 4C 8B ' ..
        'BC 24 70 01 00 00 84 C0 75 5E 48 8B 4C 24 68 48 85 C9 74 05 E8 ?? ?? ?? ?? 48 8B 4C 24 78 48 85 ' ..
        'C9 74 05 E8 ?? ?? ?? ?? 48 8B 4C 24 38 48 85 C9 74 05 E8 ?? ?? ?? ?? 48 8B 4C 24 48 48 85 C9 74 ' ..
        '05 E8 ?? ?? ?? ?? 48 83 3F 00 74 15 48 8B 47 10 48 8D 4F 20 48 85 C0 48 0F 45 C8 48 8B 01 FF 50 ' ..
        '10 32 C0 E9 ?? ?? ?? ??',
        -- Puts gems around a point: the search, and what it does with its places
        '48 8B 89 F0 00 00 00 48 89 44 24 28 48 8D 45 B7 48 89 44 24 20 E8 ?? ?? ?? ?? 84 C0 74 2C 48 8B ' ..
        '45 7F 48 8D 55 B7 48 89 44 24 30 4C 8B CB 48 8B 45 6F 45 8B C4 48 89 74 24 28 49 8B CF 48 89 44 ' ..
        '24 20 E8 ?? ?? ?? ?? 44 8B E0',
        write = function(ctx, search, gems)
            ctx[search + 0x81] = 0x33
            ctx[gems + 0x1D] = 0x29
        end,
    },
    {
        what = 'liquid morkite well',
        -- Looks for the well's place: the loop over the places of one search
        '48 83 7F 18 00 74 6A 41 8B 06 41 2B 46 08 83 F8 02 7F 5E 49 8B 0F E8 ?? ?? ?? ?? 48 8B 4F 18 48 ' ..
        '8B D0 4C 8B C3 E8 ?? ?? ?? ?? 84 C0 74 16 49 8B 17 41 B1 01 48 8B 4F 18 4C 8B C3 E8 ?? ?? ?? ?? ' ..
        '84 C0 75 2D 48 83 C3 50 48 3B DD 75 B3',
        write = function(ctx, at) ctx[at + 0x11] = 0x7E end,
    },
    {
        what = 'black box',
        -- Looks for the black box's place: the loop over the places of one search
        '4C 8B 4C 24 38 8D 42 FF 48 63 C8 48 8D 1C 89 48 C1 E3 04 49 03 D9 41 83 FE 02 76 36 4C 8B C3 49 ' ..
        '8B D7 48 8B CF E8 ?? ?? ?? ?? 84 C0 74 1B 48 8B 54 24 50 41 B1 01 4C 8B C3 48 8B CF E8 ?? ?? ?? ' ..
        '?? 84 C0 0F 85 ?? ?? ?? ?? 8B 54 24 40 4C 8B 4C 24 38',
        write = function(ctx, at) emit(ctx, at + 0x1A, '66 90') end,
    },
    {
        what = 'drop pod repairs',
        -- How likely a place is for a repair, by its height
        '48 8B 43 18 F3 0F 10 1D ?? ?? ?? ?? F3 0F 10 48 08 F3 0F 5C 4F 08 0F 54 0D ?? ?? ?? ?? F3 0F 5E ' ..
        'C8 0F 28 C3 F3 0F 5C C1 0F 2F D8 77 0B F3 0F 5D 05 ?? ?? ?? ?? 0F 28 D8 F3 0F 59 D3 48 8B 5C 24 ' ..
        '30 0F 28 C2 48 83 C4 20 5F C3',
        write = function(ctx, at)
            emit(ctx, at + 0x28, '0F 1F 44 00 00')
            ctx[at + 0x2F] = 0x5F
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

return rules('mission_placement_fix', FIXES)
