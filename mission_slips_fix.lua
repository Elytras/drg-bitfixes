-- bitfix/mission_slips_fix.lua
--
-- Three slips in missions of different kinds. The host's game decides all of this, so the host needs the file (or you,
-- when you play alone). Each of the three works without the others.
--
-- tethers: a power tether of an Industrial Sabotage joins the best of its neighbours: the nearest, unless another has
-- a higher rank. When that one could not be reached, it could join a far one before a near one, because the sorting
-- ended as soon as one round had nothing to swap, which says nothing about the rest:
--
--   7332  if nothing was swapped: done   ->   on to the next round
--
-- regenerative bugs: with this warning everything that spawned healed itself, friends and harmless critters too. The
-- warning says that it means hostile ones, but nobody read that. Now it is asked:
--
--   4FF9  give(effect)   ->   if (the warning asks for no kind, or the pawn is of that kind) give(effect)
--
-- kills after the end: the end screen could show more XP for kills than you were given. The rewards are worked out when
-- the mission ends, but the game went on counting what Bosco or a turret still shot, and the end screen adds the kills
-- up anew. Now the count stops when the mission ends. Everything else that listens for a kill still hears of it:
--
--   1099  kills = kills + 1   ->   if (the mission has not ended) kills = kills + 1
--
-- The new lines for the regenerative bugs stand where the game puts together a line for its log, which the shipped game
-- never writes.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "mission_slips_fix: ...: patched at ..." for each of the
--          three.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'tethers',
        -- UTetherComponent, its neighbours are sorted: the end of a round
        '41 8B 47 08 3B C8 0F 8C ?? ?? ?? ?? 84 D2 74 18 8B 4C 24 20 48 8B 75 C7 FF C1 89 4C 24 20 39 44 24 ' ..
        '24 0F 8C ?? ?? ?? ??',
        write = function(ctx, at) emit(ctx, at + 0xE, '66 90') end,
    },
    {
        what = 'regenerative bugs',
        -- UStatusEffectMissionBP::OnEnemySpawned
        '48 85 D2 74 51 48 89 5C 24 08 57 48 83 EC 20 48 8B DA 48 8B F9 E8 ?? ?? ?? ?? 4C 8B 43 10 4C 8D 48 ' ..
        '30 48 63 40 38 41 3B 40 38 7F 20 48 8B D0 49 8B 40 30 4C 39 0C D0 75 13 48 8B 57 70 45 33 C0 48 8B ' ..
        '8B C8 02 00 00 E8 ?? ?? ?? ?? 48 8B 5C 24 30 48 83 C4 20 5F C3',
        -- FGameplayTagQuery::Matches
        '48 83 EC 48 33 C0 48 89 4C 24 20 48 8D 4C 24 20 48 89 44 24 28 88 44 24 30 E8 ?? ?? ?? ?? 48 83 C4 ' ..
        '48 C3',
        -- ADebrisLocationFinder::Tick, no place found: a line for the log, up to its end
        'BA 3A 00 00 00 48 89 75 B7 48 8D 4D B7 48 89 75 BF E8 ?? ?? ?? ?? 8B 55 BF 8D 42 3A 89 45 BF 3B 45 ' ..
        'C3 7E 09 48 8D 4D B7 E8 ?? ?? ?? ?? 48 8B 4D B7 4C 8D 05 ?? ?? ?? ?? 41 B9 3A 00 00 00 B8 3F 00 00 ' ..
        '00 41 8B D1 66 89 44 24 20 E8 ?? ?? ?? ?? 44 8B 0D ?? ?? ?? ?? 48 8D 05 ?? ?? ?? ?? F3 0F 10 15 ?? ' ..
        '?? ?? ?? BA FF FF FF FF 48 8B 0D ?? ?? ?? ?? 48 89 44 24 30 48 8D 45 B7 C6 44 24 28 01 48 89 44 24 ' ..
        '20 E8 ?? ?? ?? ?? 48 8B 4D B7 48 85 C9 74 05 E8 ?? ?? ?? ??',
        write = function(ctx, at, matches, line)
            if ctx[target(ctx, line + 0x86)] ~= 0xC2 then
                return 'the game writes that line of its log: NOTHING written'
            end
            local give, asked = target(ctx, at + 0x48), emit(ctx, line, 'E9', line + 152)
            ctx[at + 4] = 0x50
            local done = emit(ctx, at + 0x2A,
                '7F 1F 49 8B 50 30 4C 39 0C C2 75 15',              -- the question for its class, 3 bytes shorter
                '48 8D 93 A8 02 00 00 48 8D 4F 28 E8', matches,     -- lea rdx, [rbx+2A8h]: its tags / lea rcx, [rdi+28h]
                'E9', asked)
            emit(ctx, done, '48 8B 5C 24 30 48 83 C4 20 5F C3 90')  -- the end, as before
            emit(ctx, asked, '84 C0 75 06',                         -- test al, al / jnz
                '83 7F 48 00 75 1D',                                -- cmp dword [rdi+48h], 0: it asks for no kind / jne
                '48 8B 57 70 45 33 C0 48 8B 8B C8 02 00 00',        -- mov rdx, [rdi+70h] / r8d = 0 / rcx, [rbx+2C8h]
                '48 8B 5C 24 30 48 83 C4 20 5F E9', give,           -- the end, and jmp to what gives the effect
                'E9', done)
        end,
    },
    {
        what = 'kills after the end',
        -- UEnemyHealthComponent, somebody died who counts as an enemy: the count, and whoever listens is told
        '48 8B CF E8 ?? ?? ?? ?? 49 8B CF FF 80 28 02 00 00 49 8B 07 FF 50 10 48 8D 15 ?? ?? ?? ?? 4C 89 75 ' ..
        'BF 48 8D 4D BF 4C 89 75 C7 48 8B D8 4C 89 75 CF 4C 89 75 D7 E8 ?? ?? ?? ?? 48 8D 8F 50 03 00 00 48 ' ..
        '89 5D DF 48 8D 55 BF E8 ?? ?? ?? ?? 48 8B 4D CF 48 85 C9 74 05 E8 ?? ?? ?? ?? 48 8B 4D BF 48 85 C9 ' ..
        '74 05 E8 ?? ?? ?? ??',
        -- AGameState::HasMatchEnded
        '48 8B 81 70 02 00 00 48 3B 05 ?? ?? ?? ?? 74 0C 48 3B 05 ?? ?? ?? ?? 74 03 32 C0 C3 B0 01 C3',
        write = function(ctx, at, has_ended)
            local stats, no_tags, add_tags = target(ctx, at + 4), target(ctx, at + 0x1A), target(ctx, at + 0x36)
            local tell, free = target(ctx, at + 0x4A), target(ctx, at + 0x58)
            emit(ctx, at, '48 8B CF E8', has_ended, '84 C0 75 0E',  -- mov rcx, rdi / test al, al / jnz: over the count
                '48 8B CF E8', stats, 'FF 80 28 02 00 00',          -- inc dword [rax+228h]
                '49 8B CF 49 8B 07 FF 50 10 48 8D 15', no_tags,     -- from here on as before, in fewer bytes
                '48 8D 4D BF 0F 57 C0 48 8B D8 0F 11 01 0F 11 41 10 E8', add_tags,
                '48 8D 8F 50 03 00 00 48 89 5D DF 48 8D 55 BF E8', tell,
                '48 8B 4D CF E8', free, '48 8B 4D BF E8', free, '0F 1F 40 00')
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

return rules('mission_slips_fix', FIXES)
