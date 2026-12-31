-- bitfix/satchel_charge_fix.lua       for whoever hosts the game, or plays alone
--
-- A satchel charge (C4) that explodes when it is shot (an upgrade), and one that is picked up again: with no other
-- charge laid, the next time you took it in hand you held the detonator and not the next charge, and had to click it
-- first, for nothing. The game keeps a list of the charges that are laid, and whether there is one. A charge that
-- went off by itself stayed on the list. One that was picked up emptied the whole list, so others that were laid
-- could no longer be set off, and it still counted as one laid. Now both take just this charge off the list, and see
-- whether another is left:
--
--   0270  exploded by itself: nothing   ->   exploded by itself: forget(charge)
--   02E0  picked up: list = empty   ->   picked up: forget(charge)
--
-- The two functions stand side by side and have the same stack, so each now does a part for both, and no new room is
-- needed.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "satchel_charge_fix: laid charges: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'laid charges',
        -- ADetPack::OnDetPackDeath
        '40 53 48 83 EC 20 80 B9 82 02 00 00 00 48 8B D9 74 56 80 B9 F0 00 00 00 03 75 4D 80 B9 80 02 00 ' ..
        '00 00 75 44 C6 81 80 02 00 00 01 E8 ?? ?? ?? ?? 48 8B 8B 78 02 00 00 48 85 C9 74 2C 48 8B 89 48 ' ..
        '04 00 00 48 8B 01 FF 90 10 04 00 00 85 C0 7E 18 48 8B 8B 78 02 00 00 C6 81 B2 04 00 00 00 48 83 ' ..
        'C4 20 5B E9 ?? ?? ?? ?? 48 83 C4 20 5B C3',
        -- ADetPack::OnDetPackPickedUp, 70h bytes further on
        '40 53 48 83 EC 20 48 8B D9 48 39 91 E0 00 00 00 75 70 80 B9 F0 00 00 00 03 75 67 48 8B 89 78 02 ' ..
        '00 00 48 85 C9 74 5B 48 8B 89 48 04 00 00 BA 01 00 00 00 E8 ?? ?? ?? ?? 48 8B 8B 78 02 00 00 48 ' ..
        '81 C1 88 04 00 00 8B 41 0C C7 41 08 00 00 00 00 85 C0 79 07 33 D2 E8 ?? ?? ?? ?? 48 8B 8B 78 02 ' ..
        '00 00 C6 81 B2 04 00 00 00 E8 ?? ?? ?? ?? 41 B0 01 48 8B CB 41 0F B6 D0 48 83 C4 20 5B E9 ?? ?? ' ..
        '?? ?? 48 83 C4 20 5B C3',
        write = function(ctx, shot, picked)
            if picked ~= shot + 0x70 then return 'the two are not side by side: NOTHING written' end
            local explode, show = target(ctx, shot + 0x2C), target(ctx, shot + 0x64)
            local add, destroy = target(ctx, picked + 0x34), target(ctx, picked + 0x7E)
            emit(ctx, shot,
                '40 53 48 83 EC 20 80 B9 82 02 00 00 00 48 8B D9 74 70',        -- goes off when shot? / not: done
                '80 B9 F0 00 00 00 03 75 67 80 B9 80 02 00 00 00 75 5E',        -- host? / has it exploded?
                'C6 81 80 02 00 00 01 E8', explode,                             -- it has now / tell of it
                'C6 44 24 30 00',                                               -- [rsp+30h] = is it to go? no
                -- both, forget(charge):
                '48 8B 8B 78 02 00 00 48 85 C9 74 41',                          -- mov rcx, [rbx+278h]: the item / none
                '48 81 C1 88 04 00 00 48 8B 11 8B 41 08 45 33 C0',              -- its list / rdx, eax: where, how many
                'FF C8 78 11 48 39 1C C2 75 05 48 83 24 C2 00',                 -- each: is it this one? then none
                '4C 0B 04 C2 EB EB',                                            -- or r8, [rdx+rax*8] / the next
                '4D 85 C0 0F 95 41 2B EB 44')                                   -- is one laid? / on in the other
            emit(ctx, picked,
                '40 53 48 83 EC 20 48 8B D9 48 39 91 E0 00 00 00 74 06',        -- is it the owner?
                '48 83 C4 20 5B C3',                                            -- done, for both
                '80 B9 F0 00 00 00 03 75 F1 48 8B 89 78 02 00 00 48 85 C9 74 E5',   -- host? / rcx = the item / none
                '48 8B 89 48 04 00 00 6A 01 5A E8', add,                        -- one more in the pocket
                'C6 44 24 30 01 EB 82',                                         -- it is to go / forget(charge)
                -- both: is there one in the pocket? Then it, and not the detonator, comes in hand
                '48 8B 49 C0 48 8B 01 FF 90 10 04 00 00 85 C0 7E 13',
                '48 8B 8B 78 02 00 00 C6 81 B2 04 00 00 00 E8', show,
                '80 7C 24 30 00 74 A4',                                         -- is it to go?
                '41 B0 01 B2 01 48 8B CB 48 83 C4 20 5B E9', destroy,
                'CC CC CC CC CC CC CC CC')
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

return rules('satchel_charge_fix', FIXES)
