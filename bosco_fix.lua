-- bitfix/bosco_fix.lua
--
-- Five slips of Bosco. Each of them works without the others. Only who plays alone has a Bosco, and only his game needs it.
--
-- strikes: after he had cracked a treasure nut with his pickaxe, his body went on as if he still struck, through every
-- later job. Going over to something else clears all of its signs, but this one was forgotten:
--
--   F670  striking stays   ->   striking = false
--
-- rocket: after his rocket or his cryo grenade he went back to you, though the target still lived. Both are marked with
-- "chase it if it survived" as what comes next, but that had no code of its own and did the same as "follow the dwarf".
-- Now he goes on to attack what he shot at, as if you had pointed at it; if it is dead by then, he comes back:
--
--   C360  follow   ->   if (it has a target) attack(target) else follow
--
-- vein: where you dug in the vein he was sent to, he now and then struck at air. A hole takes the places near it off his
-- list, but the one behind each that went was not looked at:
--
--   BF55  remove(i); i = i + 1   ->   remove(i)
--
-- behind you: when he is to stay out of your way he looks for a place behind you, but looked for it around the middle of
-- the world, where there hardly ever is one, and took any place behind you then, in the rock, too:
--
--   F0E5  place = nearest way point to (behind)   ->   place = nearest way point to (you + behind) - you
--
-- in your way: he looked for another place whenever a wall, or anything else, came within 3 m of your eyes, or went.
-- Whether he is in the way was yes for whatever is there. Now it has to be him:
--
--   6DEB  something is there   ->   something is there and it is Bosco
--
-- The new code for the rocket takes the room of a function of the game that does nothing.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "bosco_fix: ...: patched at ..." for each of the five.
--
local emit, target      -- both at the end of the file

-- The game has some functions that only built a line for the debug screen, which the shipped game leaves out: nobody needs
-- them. `length` is their line's and `next` the code behind them, which tell one from another. They give their stack back
-- as they took it, so new code that takes as much has room there, from the fifth byte on; the function itself becomes a ret.
local function only_a_line(length, next)
    return (('48 83 EC 58 33 C0 48 8D 4C 24 40 48 89 44 24 40 48 89 44 24 48 8D 50 LL E8 ?? ?? ?? ?? 8B 54 24 48 8D 42 LL ' ..
        '89 44 24 48 3B 44 24 4C 7E 0A 48 8D 4C 24 40 E8 ?? ?? ?? ?? 48 8B 4C 24 40 4C 8D 05 ?? ?? ?? ?? 41 B9 LL 00 ' ..
        '00 00 B8 3F 00 00 00 41 8B D1 66 89 44 24 20 E8 ?? ?? ?? ?? 44 8B 0D ?? ?? ?? ?? 48 8D 05 ?? ?? ?? ?? F3 0F ' ..
        '10 15 ?? ?? ?? ?? BA FF FF FF FF 48 8B 0D ?? ?? ?? ?? 48 89 44 24 30 48 8D 44 24 40 C6 44 24 28 01 48 89 44 ' ..
        '24 20 E8 ?? ?? ?? ?? 48 8B 4C 24 40 48 85 C9 74 05 E8 ?? ?? ?? ?? 48 83 C4 58 C3 CC CC CC CC CC ' .. next)
        :gsub('LL', ('%02X'):format(length)))
end

-- ABoscoController::EnemiesFound, its end: he attacks the nearest one. It has a new task, its target, and fights.
local ATTACK = '48 8B 8E F8 02 00 00 48 8D 15 ?? ?? ?? ?? 41 B0 01 E8 ?? ?? ?? ?? 48 8B 8E F8 02 00 00 48 8D 15 ?? ?? ?? ?? ' ..
    '4D 8B C6 E8 ?? ?? ?? ?? B2 02 48 8B CE E8'

local FIXES = {
    {
        what = 'strikes',
        -- ABosco::OnRep_State: IsFiring, IsInRangeToMine, IsPreparedToMine and IsMining, then IsReviving behind IsMelee
        '44 89 B3 0C 07 00 00 44 88 B3 11 07 00 00 4C 39 B3 58 02 00 00',
        write = function(ctx, at) emit(ctx, at + 7, '44 89 B3 0E 07 00 00') end,        -- the last four of the six, at once
    },
    {
        what = 'rocket',
        -- UStandardExitStrategy::Exit(Bosco, controller), which UChaseIfTargetSurvived has as well
        '33 D2 49 8B C8 E9 ?? ?? ?? ?? CC CC CC CC CC CC 48 89 5C 24 08 57 48 83 EC 20 48 8B 81',
        -- UBoscoAbillityComponent::Finished: which of the two abilities it was, MayExit and Exit, its target is forgotten
        '0F B6 83 F9 04 00 00 83 E8 01 74 12 83 F8 01 74 04 33 FF EB 10 48 8B BB D8 03 00 00 EB 07 48 8B BB D0 03 00 ' ..
        '00 4C 8B 83 20 07 00 00 4D 85 C0 74 48 48 85 FF 74 43 48 8B 87 38 01 00 00 48 85 C0 74 37 48 8B 48 50 48 85 ' ..
        'C9 74 2E 48 8B 01 48 8B D3 FF 90 70 02 00 00 84 C0 74 1E 48 8B 87 38 01 00 00 48 8B D3 4C 8B 83 20 07 00 00 ' ..
        '48 8B 48 50 48 8B 01 FF 90 78 02 00 00 F2 0F 10 05 ?? ?? ?? ?? 48 8B 7C 24 30 F2 0F 11 86 E8 00 00 00 8B 05 ' ..
        '?? ?? ?? ?? 89 86 F0 00 00 00 48 C7 86 F8 00 00 00 00 00 00 00',
        -- ABoscoController::OnTargetDied: was it an order
        '40 53 48 83 EC 20 80 B9 BD 06 00 00 00 48 8B D9 C6 81 BC 06 00 00 00',
        ATTACK,
        only_a_line(0x2C, '40 53 48 83 EC 20 48 8B 51 60'),             -- ABoscoController::CarriableDrop
        write = function(ctx, exit, _, _, attack, room)
            local set_state, code = target(ctx, exit + 6), room + 4
            local follow = code + 0x80
            ctx[room] = 0xC3
            local e = emit(ctx, code,
                '48 83 EC 58 4C 89 44 24 50',                           -- the controller
                '48 8B 01 48 8B 80 70 02 00 00 66 81 38 B0 01',         -- MayExit has to be "yes, always": the one that
                '75', ('%02X'):format(follow - code - 0x1A),            --   goes on cleaning has its own and follows
                '80 BA F9 04 00 00 02 48 8B 82 D0 03 00 00 48 0F 44 82 D8 03 00 00',    -- the ability
                '48 8B 80 F8 00 00 00 48 85 C0',                        -- its target
                '74', ('%02X'):format(follow - code - 0x3C),
                '48 89 44 24 48 41 C6 80 BD 06 00 00 01',               -- it is an order
                '49 8B 88 F8 02 00 00 48 8D 15', target(ctx, attack + 0xA), '41 B0 01 E8', target(ctx, attack + 0x12),
                '48 8B 4C 24 50 48 8B 89 F8 02 00 00 48 8D 15', target(ctx, attack + 0x20),
                '4C 8B 44 24 48 E8', target(ctx, attack + 0x28),
                'B2 02 EB 02',                                          -- Fight
                -- follow:
                '33 D2 48 8B 4C 24 50 48 83 C4 58 E9', set_state)
            assert(e == follow + 0x10)
            emit(ctx, exit, 'E9', code)
        end,
    },
    {
        what = 'vein',
        -- ABoscoController::OnDug: one place goes off the list, and the loop goes on
        '8D 41 FF 48 8D 8F 98 06 00 00 89 87 A0 06 00 00 E8 ?? ?? ?? ?? FF C3 48 83 C6 0C 3B 9F A0 06 00 00 0F 8C',
        write = function(ctx, at)
            emit(ctx, at, 'FF 8F A0 06 00 00 48 8D 8F 98 06 00 00 E8', target(ctx, at + 0x11), 'EB 07 90')
        end,
    },
    {
        what = 'behind you',
        -- ABoscoController::GenerateRelativeLocation: behind, the search, and what he goes to from your eyes
        'F3 44 0F 11 54 24 40 F3 0F 11 7C 24 44 F3 44 0F 11 44 24 48 E8 ?? ?? ?? ?? 0F 28 DE 4C 8D 44 24 40 48 8D 54 24 ' ..
        '60 48 8B 88 08 03 00 00 E8 ?? ?? ?? ?? F2 0F 10 00 F2 0F 11 83 6C 04 00 00 8B 40 08 89 83 74 04 00 00 F3 0F 10 ' ..
        '4C 24 50',
        write = function(ctx, at)
            emit(ctx, at,
                '44 0F 14 D7 45 0F 16 D0',              -- unpcklps xmm10, xmm7 / movlhps xmm10, xmm8
                '44 0F 58 54 24 50 44 0F 29 54 24 40')  -- addps xmm10, [rsp+50h]: your eyes / movaps [rsp+40h], xmm10
            emit(ctx, at + 0x32,
                '0F 10 00 0F 5C 44 24 50',              -- movups xmm0, [rax] / subps xmm0, [rsp+50h]
                '66 0F 73 F8 04 0F 11 83 68 04 00 00 90')       -- pslldq xmm0, 4 / movups [rbx+468h], xmm0; +468h is next
        end,
    },
    {
        what = 'in your way',
        -- ABoscoController::IsInTheWay: is there a dwarf at all; the search along his look, and the end
        'E8 ?? ?? ?? ?? 84 C0 0F 84 6B 01 00 00 48 8B 8B 88 06 00 00 E8 ?? ?? ?? ?? 48 8B D0 48 8D 4D 00',
        'E8 ?? ?? ?? ?? 0F B6 D8 EB 07 0F B6 9B 68 03 00 00 48 8B 4D 60 48 8B BC 24 98 01 00 00 48 85 C9 74 05 E8 ?? ' ..
        '?? ?? ?? 48 8B 4D 40 48 85 C9 74 05 E8 ?? ?? ?? ?? 0F B6 C3 48 8B 4D 70',
        -- ABoscoController::EnemiesFound: Bosco is told whom to turn to
        '48 8D 8E 7C 06 00 00 E8 ?? ?? ?? ?? 48 8B C8 4C 8D 05 ?? ?? ?? ?? 49 8B D6 E8',
        write = function(ctx, dwarf, at)
            if target(ctx, dwarf + 9) ~= at + 0xA then return 'the function has changed: NOTHING written' end
            local free = target(ctx, at + 0x23)         -- FMemory::Free, which takes null as well
            emit(ctx, dwarf + 9, at + 0x17)
            emit(ctx, at + 5,
                '48 8B 8B 7C 06 00 00 48 3B 4D D8',     -- mov rcx, [rbx+67Ch]: Bosco / cmp rcx, [rbp-28h]: whom it hit
                '0F 94 C3 22 D8 EB 06',                 -- setz bl / and bl, al / jmp over the next
                '8A 9B 68 03 00 00',                    -- mov bl, [rbx+368h]: no dwarf, as it was
                '48 8B BD 98 00 00 00',                 -- mov rdi, [rbp+98h]
                '48 8B 4D 60 E8', free, '48 8B 4D 40 E8', free, '8B C3')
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

return rules('bosco_fix', FIXES)
