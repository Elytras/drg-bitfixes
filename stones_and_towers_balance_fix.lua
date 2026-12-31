-- bitfix/stones_and_towers_balance_fix.lua
--
-- Three mistakes in how core stones and the lithophage's spore towers send enemies. They change how hard a fight is, so
-- they have a file of their own: the first makes a core stone easier, the other two make the spore towers harder. Only the
-- host needs it, and then it works for everyone. Nobody else has to have it.
--
-- reinforcements: a core stone whose rifts no enemy can reach you from calls other enemies instead, with a pause of 10
-- seconds. But it compared the mission's clock with those 10 seconds, not the time since the last call, so it called every
-- time it looked, which is every 5 seconds:
--
--   2D33  if now ~= 10   ->   if now - last >= 10
--
-- nearest towers: two of the spore towers send worm pods, which should be the two nearest to the team. They were sorted by
-- how far they are only after the two had been chosen, so it was the same two from the start, wherever you were. Now the
-- choice is made once more after the sorting:
--
--   CC53  choose; sort   ->   choose; sort; choose
--
-- worms in a pod: one worm came out of each pod. It should be two, times what the hazard level does to the number of
-- enemies. The game works that out, lets one worm out, takes one off the number and stops there. Now it goes on until
-- none is left:
--
--   276A  worm; count = count - 1   ->   repeat worm; count = count - 1 until count <= 0
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "stones_and_towers_balance_fix: ...: patched at ..." for each
--          of the three.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'reinforcements',
        -- ARiftCrystal::Tick: the clock, the pause, the call, when the last one was
        '48 8B 07 48 8B CF F3 0F 10 B7 34 05 00 00 FF 90 60 01 00 00 F3 0F 10 80 A0 05 00 00 F3 0F 5C C6 ' ..
        '41 0F 2E C1 7A 06 0F 84 ?? ?? ?? ?? 48 8B CF E8 ?? ?? ?? ?? 48 8B 07 48 8B CF FF 90 60 01 00 00 ' ..
        '8B 88 A0 05 00 00 89 8F 38 05 00 00',
        write = function(ctx, at)
            local over = target(ctx, at + 0x28)
            emit(ctx, at + 6,
                'FF 90 60 01 00 00 F3 0F 10 80 A0 05 00 00',        -- call [rax+160h] / movss xmm0, [rax+5A0h]
                'F3 0F 5C 87 38 05 00 00 0F 2F 87 34 05 00 00',     -- subss xmm0, [rdi+538h] / comiss xmm0, [rdi+534h]
                '0F 82', over, '0F 1F 00')                          -- jb over it
        end,
    },
    {
        what = 'nearest towers',
        -- UPlagueObjective's timer: from the last to the first of those that are left, which of them send pods / is any left?
        '8D 7B FF 85 FF 0F 88 ?? ?? ?? ?? 48 89 6C 24 70 4C 63 F7 4C 89 64 24 48',
        -- Where the team is, and the sorting. r13, the game's state, isn't used after it
        '49 8B 8D ?? ?? ?? ?? E8 ?? ?? ?? ?? 44 0F B6 44 24 60 4C 8D 4C 24 20 8B D3 48 8B CE F2 0F 10 00 8B ' ..
        '40 08 F2 0F 11 44 24 20 89 44 24 28 E8 ?? ?? ?? ?? 4C 8B 7C 24 30',
        write = function(ctx, choose, sort)
            local middle, sorting = target(ctx, sort + 8), target(ctx, sort + 0x2E)
            local proximity = ('%02X %02X %02X %02X'):format(ctx[sort + 3], ctx[sort + 4], ctx[sort + 5], ctx[sort + 6])
            emit(ctx, sort,
                '4D 85 ED 74 2D 49 8B 8D', proximity,               -- test r13, r13 / jz done / mov rcx, [r13+..]
                '45 33 ED E8', middle,                              -- xor r13d, r13d / call: where the team is
                '0F 10 00 4C 8D 4C 24 20 0F 11 44 24 20',           -- movups xmm0, [rax] / lea r9, [rsp+20h] / movups [r9], xmm0
                '8B D3 48 8B CE E8', sorting, 'E9', choose, '66 90')    -- mov edx, ebx / mov rcx, rsi / call / jmp
        end,
    },
    {
        what = 'worms in a pod',
        -- AWormPod: the kind of worm, where, and the number
        '48 8B 07 48 8B CF 48 89 9C 24 98 00 00 00 48 8B 9F 40 03 00 00 FF 90 60 01 00 00 48 8B C8 E8 ?? ' ..
        '?? ?? ?? 48 8B 8F 40 03 00 00 48 8D 54 24 30 45 33 C9 4C 8B 80 E8 03 00 00 E8 ?? ?? ?? ?? 48 8B ' ..
        '8E 68 03 00 00 4C 8D 4C 24 40 C6 44 24 28 01 4C 8B C3 C7 44 24 20 FF FF FF FF 48 8B 10 E8 ?? ?? ' ..
        '?? ?? 48 8B 9C 24 98 00 00 00 48 85 C0 74 16 48 8D 8F 70 02 00 00 48 89 44 24 30 48 8D 54 24 30 ' ..
        'E8 ?? ?? ?? ?? FF 8F 70 03 00 00',
        write = function(ctx, at)
            local kind, spawn, tell = target(ctx, at + 0x3A), target(ctx, at + 0x5E), target(ctx, at + 0x81)
            emit(ctx, at + 0x23,
                '48 8B CB 48 8D 54 24 30 45 33 C9 4C 8B 80 E8 03 00 00 E8', kind,      -- mov rcx, rbx / the rest as it was
                '48 8B 8E 68 03 00 00 4C 8D 4C 24 40 C6 44 24 28 01 4C 8B C3',
                '83 4C 24 20 FF 48 8B 10 E8', spawn,                                    -- or dword [rsp+20h], -1
                '48 8B 9C 24 98 00 00 00 48 85 C0 74 16 48 8D 8F 70 02 00 00 48 89 44 24 30 48 8D 54 24 30 E8', tell,
                'FF 8F 70 03 00 00 0F 8F', at, '90')                                    -- dec dword [rdi+370h] / jg the next worm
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

return rules('stones_and_towers_balance_fix', FIXES)
