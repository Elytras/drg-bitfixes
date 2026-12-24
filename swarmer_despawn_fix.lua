-- bitfix/swarmer_despawn_fix.lua       for whoever hosts the game, or plays alone
--
-- In a team that is spread out, swarmers next to one dwarf vanish because another dwarf is far away.
--
-- In every tick UEnemySpawnManager::TickComponent looks at one enemy and at one swarmer, and takes them away when they
-- are too far from the players. For the enemy it goes by the nearest player, for the swarmer by the farthest. Now by
-- the nearest for both:
--
--   B104  movss xmm5, [-FLT_MAX]   ->   movss xmm5, [FLT_MAX]      as it starts for the enemy, at AF2C
--   B216  maxss xmm3, xmm5         ->   minss xmm3, xmm5
--   B11F  jz    (no player: B226)  ->   jz    (no player: B286)    the next swarmer; else all would be too far away
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "swarmer_despawn_fix: nearest player: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'nearest player',
        -- UEnemySpawnManager::TickComponent: the distance of a swarmer
        '83 BF 08 01 00 00 00 0F 8E ?? ?? ?? ?? 49 8B 8C 24 68 05 00 00 48 8D 9F 00 01 00 00 48 8B 03 4C ' ..
        '63 9F 44 02 00 00 F3 0F 10 2D ?? ?? ?? ?? 4A 8B 34 D8 49 63 84 24 70 05 00 00 4C 8D 14 C1 49 3B ' ..
        'CA 0F 84 ?? ?? ?? ?? 4C 8B 86 30 01 00 00 8B 15 ?? ?? ?? ?? F2 0F 10 25 ?? ?? ?? ?? 66 0F 1F 44 ' ..
        '00 00 4C 8B 09 4D 85 C0 74 28 41 0F 10 88 D0 01 00 00 48 8D 45 B0 0F 28 C1 F3 0F 11 4D B0 0F C6 ' ..
        'C1 55 0F C6 C9 AA F3 0F 11 4D B8 F3 0F 11 45 B4 EB 0C F2 0F 11 65 04 48 8D 45 04 89 55 0C F2 0F ' ..
        '10 00 8B 40 08 89 44 24 30 49 8B 81 30 01 00 00 F2 0F 11 44 24 28 48 85 C0 74 27 0F 10 88 D0 01 ' ..
        '00 00 48 8D 45 BC 0F 28 C1 F3 0F 11 4D BC 0F C6 C1 55 0F C6 C9 AA F3 0F 11 4D C4 F3 0F 11 45 C0 ' ..
        'EB 0C F2 0F 11 65 10 48 8D 45 10 89 55 18 F2 0F 10 08 48 83 C1 08 F3 0F 10 5C 24 2C 0F 28 C1 F3 ' ..
        '0F 10 54 24 28 8B 40 08 F3 0F 5C D1 F3 0F 10 4C 24 30 0F C6 C0 55 89 44 24 6C F3 0F 5C D8 F3 0F ' ..
        '5C 4C 24 6C F3 0F 59 D2 F3 0F 59 DB F3 0F 59 C9 F3 0F 58 DA F3 0F 58 D9 F3 0F 5F DD 0F 28 EB 49 ' ..
        '3B CA 0F 85 1A FF FF FF',
        -- the part right after it: too far, take it away, and on to the next one
        'F3 0F 10 87 9C 01 00 00 F3 0F 59 C0 0F 2F E8 76 4F 8B 53 08 8B C2 41 2B C3 FF C8 83 F8 01 41 0F ' ..
        '4D C6 85 C0 74 1F 4C 8B 0B 2B D0 4C 63 C0 48 63 C2 49 C1 E0 03 4B 8D 0C D9 49 8D 14 C1 E8 ?? ?? ' ..
        '?? ?? 8B 53 08 8D 42 FF 48 8B CB 89 43 08 E8 ?? ?? ?? ?? 41 B0 01 33 D2 48 8B CE E8 ?? ?? ?? ?? ' ..
        'FF 87 44 02 00 00',
        -- the start of the same for the enemy, with the greatest number there is
        '85 C9 0F 8E ?? ?? ?? ?? 41 83 BC 24 70 05 00 00 00 0F 8E ?? ?? ?? ?? F3 0F 10 2D ?? ?? ?? ?? 48 ' ..
        '8D 9F F0 00 00 00',
        write = function(ctx, at, far, enemy)
            assert(far == at + 0x148)
            emit(ctx, at + 0x2A, target(ctx, enemy + 0x1B))
            emit(ctx, at + 0x43, far + 0x60)
            ctx[at + 0x13A] = 0x5D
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

return rules('swarmer_despawn_fix', FIXES)
