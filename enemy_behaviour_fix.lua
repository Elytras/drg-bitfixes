-- bitfix/enemy_behaviour_fix.lua       for whoever hosts the game, or plays alone
--
-- Eight slips in what enemies do. Each of them works without the others. The host's game moves the enemies, so as a guest
-- you get what your host has.
--
-- flying low: where floor and ceiling are close to each other, enemies that look for a point in the air were sent into
-- the rock. The point is to be half way between the two, but the half was taken off on the wrong side of the wall:
--
--   9A18  point = near - (far - near) / 2   ->   point = near + (far - near) / 2      for x, y and z
--
-- on the watch: an enemy that is busy with something watches in between whether its target has come into reach, or whether
-- it faces it. All enemies of a kind share that switch, and whoever stopped watching turned it off for the others, too.
-- Once on it now stays on, and each still watches only while its own plan asks for it:
--
--   7D17, 7D5E  watch = false   ->   nothing
--
-- barrage: most shots of the Barrage Infector are to leave 20 to 40 degrees flatter than the others. That angle was
-- turned about the map's X axis, so it depended on the compass: right one way, wrong or aside the others. Now it is
-- turned about the axis across the shot, less than 0 is down:
--
--   B230  way = direction(turn(way, aside, up as a roll))   ->   way = direction(way) + (up, aside)
--
-- formation: enemies who walk about together went on trotting after their leader when he had found somebody to fight, and
-- the places of those who had left stayed taken. Whoever leaves is to give his place back, but the game looked for it
-- on his controller, which has none, and not on his body:
--
--   9F90  leave(controller)   ->   leave(controller.pawn)
--
-- pit jaw's flight: a pit jaw that flees is to come up at the place farthest from all dwarves, but the game measured from
-- where it was, so all places were the same and it took the first of the list:
--
--   D058  distance(dwarf, its mouth)   ->   distance(dwarf, the place)
--
-- pit jaw's room: a place where a pit jaw has no room was struck off the list and taken all the same, once:
--
--   FF97  strike it off   ->   strike it off and go on to the next place
--
-- sand shark's eyes: a sand shark that met somebody for the first time after a minute, or after a quiet minute, forgot
-- them at once. The time since it last had to do with somebody was only set after it had been looked at. Now it cannot
-- run out in between:
--
--   C4FE  target = dwarf; circle()
--      -> target = dwarf; last contact = far ahead; circle()       and then it is set as before
--
-- sand shark's leap: a sand shark that had to dive in the 0.2 seconds before its leap never leapt again. The mark that it is
-- about to leap was only taken away by the leap itself:
--
--   96DD  if (it can leap) { leap; mark = false }   ->   mark = false; if (it can leap) leap
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "enemy_behaviour_fix: ...: patched at ..." for each of the
--          eight.

local emit, target      -- both at the end of the file

-- n bytes of the game's code as they are, to be written elsewhere or because they hold a field's offset.
local function code(ctx, at, n)
    local out = {}
    for i = 1, n do out[i] = ('%02X'):format(ctx[at + i - 1]) end
    return table.concat(out, ' ')
end

local FIXES = {
    {
        what = 'flying low',
        -- UDeepPathfinderMovement::FindPathfinderOffsetPoint: something was hit on the way back from the wall
        'F3 0F 10 15 ?? ?? ?? ?? F3 0F 10 45 BF F3 0F 10 4D C7 F3 0F 5C C7 F3 41 0F 5C C9 F3 0F 59 C2 F3 ' ..
        '0F 59 CA F3 0F 5C F8 F3 0F 10 45 C3 F3 41 0F 5C C0 F3 44 0F 5C C9 F3 0F 7E CE F3 0F 10 CF 0F C6 ' ..
        'C9 E1 F3 0F 59 C2 F3 44 0F 11 4D 97 F3 44 0F 5C C0 F3 41 0F 10 C8 0F C6 C9 E1',
        write = function(ctx, at)       -- subss -> addss, for x, z and y
            for _, i in ipairs { 0x25, 0x34, 0x4F } do ctx[at + i] = 0x58 end
        end,
    },
    {
        what = 'on the watch',
        -- UBTDecorator_AttackInRange and UBTDecorator_IsFacing: the end of OnCeaseRelevant
        '48 8B 5C 24 30 88 47 08 80 66 58 FB 48 8B 74 24 38 48 83 C4 20 5F C3',
        '40 53 48 83 EC 20 48 8B D9 E8 ?? ?? ?? ?? 80 63 58 FB 48 83 C4 20 5B C3',
        write = function(ctx, reach, facing)        -- and byte [node+58h], ~4 (bNotifyTick) -> nop
            emit(ctx, reach + 8, '0F 1F 40 00')
            emit(ctx, facing + 0xE, '0F 1F 40 00')
        end,
    },
    {
        what = 'barrage',
        -- UNormalProjectileAttack::Fire: xmm9 is the angle upwards, xmm0 gets the one aside, then the way is turned
        'F3 0F 5C F7 F3 44 0F 11 4C 24 48 25 FF 7F 00 00 F3 44 0F 11 64 24 30 4C 8D 44 24 30 F3 44 0F 11 ' ..
        '5C 24 34 48 8D 54 24 50 F3 44 0F 11 54 24 38 48 8D 4C 24 40 66 0F 6E C0 0F 5B C0 F3 0F 5E 05 ?? ' ..
        '?? ?? ?? F3 0F 59 C6 F3 0F 58 C7 F3 0F 11 44 24 44 E8 ?? ?? ?? ?? 48 8D 54 24 60 48 8D 4C 24 50 ' ..
        'E8 ?? ?? ?? ?? 48 83 7B 50 00 F2 0F 10 00 8B 40 08 F2 0F 11 44 24 40',
        write = function(ctx, at)
            ctx[at + 0x27], ctx[at + 0x33] = 0x60, 0x30     -- lea rdx, [rsp+60h]: out / lea rcx, [rsp+30h]: the way
            emit(ctx, at + 0x4B,
                '44 0F 14 C8 E8', target(ctx, at + 0x61),   -- unpcklps xmm9, xmm0 / call FVector::ToOrientationRotator
                '44 0F 58 4C 24 60 44 0F 29 08',            -- addps xmm9, [rsp+60h] / movaps [rax], xmm9
                '0F 1F 80 00 00 00 00')
        end,
    },
    {
        what = 'formation',
        -- UBTDecorator_FormationGuard::OnNodeDeactivation, all of it
        '40 53 48 83 EC 20 48 8B 02 48 8B 98 A0 00 00 00 48 85 DB 74 30 E8 ?? ?? ?? ?? 48 8B 4B 10 4C 8D ' ..
        '40 30 48 63 40 38 3B 41 38 7F 1A 48 8B D0 48 8B 41 30 4C 39 04 D0 75 0D 48 8B CB 48 83 C4 20 5B ' ..
        'E9 ?? ?? ?? ?? 48 83 C4 20 5B C3 CC CC CC CC CC',
        write = function(ctx, at)
            emit(ctx, at + 0x10,
                '48 85 DB 74 34 48 8B 9B 50 02 00 00',      -- no controller / mov rbx, [rbx+250h]: AController::Pawn
                '48 85 DB 74 28 E8', target(ctx, at + 0x16),    -- no pawn / call its class
                '48 8B 4B 10 48 63 50 38 3B 51 38 7F 16',   -- is he of it? As before, in fewer bytes
                '48 83 C0 30 48 8B 49 30 48 39 04 D1 75 08',
                '48 8B CB E8', target(ctx, at + 0x41),      -- mov rcx, rbx / call LeaveFormation
                '48 83 C4 20 5B C3')
        end,
    },
    {
        what = "pit jaw's flight",
        -- APitJaw::TryGetSafestRelocationPoint: how far a dwarf is from its mouth
        'F2 0F 10 30 48 8D 54 24 64 8B 40 08 49 8B CF 89 44 24 60 E8 ?? ?? ?? ?? 44 0F 2F CF F3 0F 10 44 ' ..
        '24 60 0F 28 D6 F3 0F 5C 40 08 0F C6 D2 55 0F 28 CE F3 0F 5C 50 04 F3 0F 5C 08 F3 0F 59 C0 F3 0F ' ..
        '59 D2 F3 0F 59 C9 F3 0F 58 D1',
        write = function(ctx, at)
            emit(ctx, at + 4,
                '8B 40 08 89 44 24 60',                     -- mov eax, [rax+8] / mov [rsp+60h], eax, as before
                '48 8B 44 24 28 48 83 C0 10 0F 1F 40 00')   -- mov rax, [rsp+28h]: the place / add rax, 10h: where it is
        end,
    },
    {
        what = "pit jaw's room",
        -- APitJaw::FindRelocationPoints: a place is taken out of the list; and the way on to the next one
        '41 8B 4F 08 8B C1 2B 44 24 20 83 E8 01 74 23 48 8B 54 24 28 48 8B 4C 24 58 49 03 17 49 03 0F 48 ' ..
        '98 4C 8D 04 40 49 C1 E0 04 E8 ?? ?? ?? ?? 41 8B 4F 08 8D 41 FF 49 8B CF 41 89 47 08 E8 ?? ?? ?? ' ..
        '?? 0F 28 4D A0 F3 41 0F 10 9E ?? ?? ?? ??',
        '8B 44 24 20 49 83 ED 30 48 83 6C 24 28 30 FF C8 48 83 6C 24 58 30 89 44 24 20 85 C0 78 0A 48 8B ' ..
        '4C 24 60',
        write = function(ctx, at, next_place)
            ctx[at + 0xE] = 0x1F                            -- the last of the list goes through the next line, too
            emit(ctx, at + 0x2E,
                '41 FF 4F 08 49 8B CF E8', target(ctx, at + 0x3D),  -- dec dword [r15+8] / mov rcx, r15 / call shrink
                'E9', next_place, '66 90')
        end,
    },
    {
        what = "sand shark's eyes",
        -- ASharkEnemy's alert: is there a controller of the right class with a blackboard, tell both, start to circle
        'E8 ?? ?? ?? ?? 48 8B 4B 10 4C 8D 40 30 48 63 40 38 3B 41 38 0F 8F ?? ?? ?? ?? 48 8B D0 48 8B 41 ' ..
        '30 4C 39 04 D0 0F 85 ?? ?? ?? ?? 48 89 7C 24 58 48 8B BB ?? ?? ?? ?? 48 85 FF 0F 84 ?? ?? ?? ?? ' ..
        '4C 89 64 24 60 B2 01 4C 89 6C 24 68 48 8B CB 4C 89 74 24 28 4C 89 7C 24 20 E8 ?? ?? ?? ?? 4C 8B ' ..
        'C5 48 8D 15 ?? ?? ?? ?? 48 8B CF E8 ?? ?? ?? ?? B2 01 48 8B CE E8 ?? ?? ?? ??',
        -- its end, which keeps the time of the last contact
        'E8 ?? ?? ?? ?? 48 8B 06 48 8B CE FF 90 60 01 00 00 4C 8B 7C 24 20 4C 8B 74 24 28 4C 8B 6C 24 68 ' ..
        '8B 88 ?? ?? ?? ?? 89 8E ?? ?? ?? ?? 48 8B 7C 24 58 48 83 C4 30 5E 5D 5B C3',
        write = function(ctx, at, last)
            -- The class test in 7 bytes less, the rest moved up by as much, and in the room for it: the time's highest
            -- byte becomes 7Fh, which makes it a time that no mission reaches. (Its offset ends in 0, 4, 8 or C.)
            emit(ctx, at + 9,
                '48 63 50 38 3B 51 38 7F 0C',               -- movsxd rdx, [rax+38h] / cmp edx, [rcx+38h] / jg to the jne
                '48 83 C0 30 48 8B 49 30 48 39 04 D1',      -- add rax, 30h / mov rcx, [rcx+30h] / cmp [rcx+rdx*8], rax
                '0F 85', target(ctx, at + 0x16),
                code(ctx, at + 0x2B, 0x11), target(ctx, at + 0x3C),
                code(ctx, at + 0x40, 0x1A), target(ctx, at + 0x5A),
                code(ctx, at + 0x5E, 6), target(ctx, at + 0x64),
                code(ctx, at + 0x68, 4), target(ctx, at + 0x6C),
                'C6 86', ('%02X'):format(ctx[last + 0x28] + 3), code(ctx, last + 0x29, 3), '7F')   -- mov byte [rsi+463h]
        end,
    },
    {
        what = "sand shark's leap",
        -- ASharkEnemy's leap: is it alive and circles, or idle; and where the mark is taken away
        'FF 50 18 84 C0 74 09 80 BB ?? ?? ?? ?? 01 74 0D 80 BB ?? ?? ?? ?? 00 0F 85 ?? ?? ?? ??',
        '25 FF 7F 00 00 C6 83 ?? ?? ?? ?? 01 33 D2 C6 83 ?? ?? ?? ?? 00',
        write = function(ctx, at, leapt)
            -- al is 1 when it lives, else 0; the state is 0 when it is idle and 1 when it circles
            emit(ctx, at + 3,
                '38 83', code(ctx, at + 9, 4),              -- cmp [rbx+state], al
                'C6 83', code(ctx, leapt + 0x10, 4), '00',  -- mov byte [rbx+mark], 0
                '0F 87', target(ctx, at + 0x19),            -- ja: it can't
                '0F 1F 80 00 00 00 00')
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

return rules('enemy_behaviour_fix', FIXES)
