-- bitfix/stones_and_towers_fix.lua
--
-- Four small things about core stones, the lithophage's spore towers and glowing plants. Only what you see and hear
-- yourself changes, and each of them works without the others.
--
-- first blow: the first blow a core stone or a corrupted one took never pushed it. The stone keeps a list of the blows
-- that push it, each until its push is over, and goes through it from the last to the first, but stopped before the
-- first. So that one stayed on the list for good and did nothing:
--
--   20A6  for i = count - 1, i > 0   ->   for i = count - 1, i >= 0
--
-- first beam: the first beam from such a stone (to a rift or a pillar) wasn't kept on its aim while the stone turned.
-- It is the same mistake in the list of the beams:
--
--   1DDE  for i = count - 1, i > 0   ->   for i = count - 1, i >= 0
--
-- tower line: mission control praised you for a neutralized contagion spike as soon as you had landed, when none was.
-- The game says so whenever it is told how many are, the first time too, when that is 0. Now it says so when at least
-- one is, and not yet all of them (after the last one comes the line for the finished objective, as before):
--
--   BE27  if left > 0   ->   if 0 < cleaned < all
--
-- plant light: the big light in a glowing plant's trunk took twice as long to come as it should, and never went out
-- again once you had lit a part. It went down each second by a share of what it should come down to, and if that is
-- darkness, by nothing. And its two times, to come and to go, were swapped. Now it comes in the first, and goes down
-- by the light of one part in the second, which is how long that part itself takes:
--
--   2DE5  rate = goal / time to go up, -goal / time to come down   ->   goal / time to come up, -part / time to go down
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "stones_and_towers_fix: ...: patched at ..." for each of the
--          four.

local emit, target      -- both at the end of the file

-- A loop's two jumps, over it when there is nothing and back to its start: from "above 0" to "not below 0".
local function to_the_first(ctx, over, back)
    ctx[over + 1] = 0x88        -- jle -> js
    ctx[back + 1] = 0x89        -- jg -> jns
end

-- How the light, or its reach, comes from what it is (at `now` in the light, rcx) to its goal in xmm1. xmm8 is the time
-- that has passed. Offsets are four bytes of hex.
local function towards(ctx, at, now, all_lit, part, coming, going, set)
    return emit(ctx, at,
        'F3 0F 10 81', now, '0F 2F C1 73 1A',               -- movss xmm0, [rcx+now] / comiss xmm0, xmm1 / jae down
        '0F 28 D1 F3 0F 5E 95', coming,                     -- movaps xmm2, xmm1 / divss xmm2, [rbp+coming]
        'F3 41 0F 59 D0 F3 0F 58 C2 F3 0F 5D C1 EB 26',     -- mulss xmm2, xmm8 / addss xmm0, xmm2 / minss xmm0, xmm1 / jmp set
        '80 BD', all_lit, '00 75 1D',                       -- down: cmp byte [rbp+all lit], 0 / jne set
        'F3 0F 10 95', part, 'F3 0F 5E 95', going,          -- movss xmm2, [rbp+part] / divss xmm2, [rbp+going]
        'F3 41 0F 59 D0 F3 0F 5C C2 F3 0F 5F C1',           -- mulss xmm2, xmm8 / subss xmm0, xmm2 / maxss xmm0, xmm1
        '0F 28 C8 E8', set)                                 -- set: movaps xmm1, xmm0 / call
end

local FIXES = {
    {
        what = 'first blow',
        -- ARiftCrystal::Tick: the list of the blows, the start and the end of the loop
        'F2 0F 11 87 94 03 00 00 8B 05 ?? ?? ?? ?? 89 87 9C 03 00 00 44 8D 62 FF 45 85 E4 0F 8E',
        '41 FF CC 48 8D 8F F0 03 00 00 49 83 ED 14 49 83 EF 14 48 83 EE 14 45 85 E4 0F 8F',
        -- ACoreCorruptionCrystal::Tick
        'F2 0F 11 87 70 03 00 00 8B 05 ?? ?? ?? ?? 89 87 78 03 00 00 44 8D 7A FF 45 85 FF 0F 8E',
        '41 FF CF 48 8D 8F A8 03 00 00 49 83 EC 14 49 83 ED 14 48 83 EE 14 45 85 FF 0F 8F',
        write = function(ctx, over, back, over2, back2)
            to_the_first(ctx, over + 0x1B, back + 0x19)
            to_the_first(ctx, over2 + 0x1B, back2 + 0x19)
        end,
    },
    {
        what = 'first beam',
        -- The same two functions: the list of the beams, the start of the loop. The jump leads to where the loop has ended.
        '48 63 8F C0 03 00 00 45 0F 57 C9 8D 71 FF 85 F6 0F 8E',
        '48 63 8F 48 03 00 00 8D 71 FF 85 F6 0F 8E',
        write = function(ctx, rift, corrupted)
            local over, over2 = rift + 0x10, corrupted + 0x0C
            local back, back2 = target(ctx, over + 2) - 6, target(ctx, over2 + 2) - 6
            for _, jump in ipairs { back, back2 } do
                if ctx[jump] ~= 0x0F or ctx[jump + 1] ~= 0x8F then
                    return ('no loop ends at %X: NOTHING written'):format(jump)
                end
            end
            to_the_first(ctx, over, back)
            to_the_first(ctx, over2, back2)
        end,
    },
    {
        what = 'tower line',
        -- UPlagueObjective::OnRep_CurrentPlagueAmount: all there are is what there was at the start / is any left?
        '83 B9 88 01 00 00 FF 48 8B D9 75 15 66 0F 6E 81 80 01 00 00 0F 5B C0 F3 0F 2C C0 89 81 88 01 00 ' ..
        '00 83 B9 F8 01 00 00 00 7E 20 48 8B 81 A8 00 00 00 48 85 C0 75 05 E8 ?? ?? ?? ?? 48 8B 93 98 01 ' ..
        '00 00 48 8B C8 E8 ?? ?? ?? ?? 8B 83 84 01 00 00',
        write = function(ctx, at)
            emit(ctx, at + 0x0A,
                '75 0C 8B 81 80 01 00 00 89 81 88 01 00 00',    -- jne known / mov eax, [rcx+180h] / mov [rcx+188h], eax
                '8B 81 84 01 00 00 85 C0 7E 28',                -- known: mov eax, [rcx+184h] / test eax, eax / jle over it
                '3B 81 88 01 00 00 7D 20')                      -- cmp eax, [rcx+188h] / jge over it
        end,
    },
    {
        what = 'plant light',
        -- AGlowPlant::Tick: what the trunk's light and its reach are and should be
        '66 41 0F 6E C4 0F 5B C0 0F 28 C8 F3 0F 59 85 ?? ?? ?? ?? F3 0F 59 8D ?? ?? ?? ?? F3 0F 58 C7 F3 ' ..
        '0F 58 8D ?? ?? ?? ?? 0F 28 F8 F3 0F 10 99 ?? ?? ?? ?? 41 0F 28 C1 0F 2F CB F3 0F 10 25 ?? ?? ?? ' ..
        '?? 76 12 0F 28 C1 F3 0F 5E 85 ?? ?? ?? ?? F3 41 0F 59 C0 EB 22 80 BD ?? ?? ?? ?? 00 75 19 0F 2F ' ..
        'D9 76 14 0F 28 C1 F3 0F 5E 85 ?? ?? ?? ?? F3 41 0F 59 C0 F3 0F 59 C4 F3 0F 10 91 ?? ?? ?? ?? 41 ' ..
        '0F 28 F1',
        -- and what sets them
        '0F 28 D3 F3 0F 5C D1 0F 54 15 ?? ?? ?? ?? 0F 2F C2 76 11 E8 ?? ?? ?? ?? 48 8B 8D ?? ?? ?? ?? 0F ' ..
        '28 CF EB 26 41 0F 2E D1 7A 02 74 23 F3 0F 58 D8 0F 28 CB E8 ?? ?? ?? ?? 48 8B 8D ?? ?? ?? ?? F3 ' ..
        '0F 58 B1 ?? ?? ?? ?? 0F 28 CE E8 ?? ?? ?? ??',
        write = function(ctx, at, set)
            local function field(offset)        -- four bytes as they stand there
                return ('%02X %02X %02X %02X'):format(ctx[offset], ctx[offset + 1], ctx[offset + 2], ctx[offset + 3])
            end
            local first, last = at + 0x2A, set + 0x4F
            if last - first ~= 0xE1 then return ('another length at %X: NOTHING written'):format(first) end
            local going, coming, all = field(at + 0x4A), field(at + 0x6A), field(at + 0x57)
            local reach_part, light_part = field(at + 0x0F), field(at + 0x17)
            local light, reach, main = field(first + 4), field(at + 0x7B), field(set + 0x1B)
            local set_light, set_reach = target(ctx, set + 0x14), target(ctx, set + 0x4B)
            local next = towards(ctx, first, light, all, light_part, coming, going, set_light)
            next = emit(ctx, next, '48 8B 8D', main, '0F 28 CF')                -- mov rcx, [rbp+light] / movaps xmm1, xmm7
            next = towards(ctx, next, reach, all, reach_part, coming, going, set_reach)
            emit(ctx, next, 'EB', ('%02X'):format(last - next - 2))             -- jmp to the end
            for spare = next + 2, last - 1 do ctx[spare] = 0xCC end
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

return rules('stones_and_towers_fix', FIXES)
