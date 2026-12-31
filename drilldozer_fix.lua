-- bitfix/drilldozer_fix.lua
--
-- Two slips of the Drilldozer on an Escort Duty. The host's game drives it, so the host needs the file (for the second
-- one also when you play alone). Each of the two works without the other.
--
-- turning: on the others' screens the Drilldozer twitched when it turned through west. The host tells them how fast it
-- turns, by its heading now and a frame ago, and from 180 to -180 degrees that counted as a whole round. Now each angle
-- goes the short way round:
--
--   8772  speed = turn / seconds   ->   speed = (turn - 360 * round(turn / 360)) / seconds
--
-- places to attack: enemies attack the Drilldozer from numbered places, and there can be fewer of these than before.
-- Then the last ones have to leave the two lists of free places, on the ground and in the air. The game took off the
-- first ones instead, as many as there were attackers, so some places stayed empty and some that were gone were used:
--
--   FB61  for each attacker i: remove i from the free places   ->   remove all from the new number on
--   FCA1  the same for the flying ones
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "drilldozer_fix: ...: patched at ..." for each of the two.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'turning',
        -- AEscortMule::Tick on the host: the turn since the last frame, by the time, made a rotation
        '8B 40 08 89 44 24 38 E8 ?? ?? ?? ?? 0F 28 C6 48 8D 54 24 70 0F 28 CE 48 8D 4C 24 40 0F C6 C9 55 F3 ' ..
        '0F 5C 00 F3 0F 10 50 04 F3 0F 10 58 08 F3 0F 5C CA F3 0F 59 C7 F3 0F 59 CF F3 0F 11 44 24 40 F3 0F ' ..
        '10 44 24 38 F3 0F 5C C3 F3 0F 11 4C 24 44 F3 0F 59 C7 F3 0F 11 44 24 48 E8 ?? ?? ?? ??',
        write = function(ctx, at)
            emit(ctx, at + 0xC, '48 8D 54 24 70 48 8D 4C 24 40',    -- lea rdx, [rsp+70h] / lea rcx, [rsp+40h]
                '0F 10 44 24 30 0F 10 08 0F 5C C1',                 -- movups xmm0, [rsp+30h] / xmm1, [rax] / subps xmm0, xmm1
                'B8 00 00 B4 43 66 0F 6E C8 0F C6 C9 00',           -- xmm1 = 360, 360, 360, 360
                '0F 28 D0 0F 5E D1 66 0F 5B D2 0F 5B D2',           -- xmm2 = round(xmm0 / xmm1)
                '0F 59 D1 0F 5C C2',                                -- mulps xmm2, xmm1 / subps xmm0, xmm2
                '0F C6 FF 00 0F 59 C7 0F 11 01',                    -- by the seconds in xmm7 / movups [rcx], xmm0
                '0F 1F 84 00 00 00 00 00 0F 1F 80 00 00 00 00')
        end,
    },
    {
        what = 'places to attack',
        -- UAttackerPositioningComponent, a new number of attackers that is not higher: those on the ground
        '44 8B B5 C8 00 00 00 45 2B F0 0F 88 ?? ?? ?? ?? 48 8D 9D C0 00 00 00 41 8B F6 48 89 9C 24 88 00 00 ' ..
        '00 0F 1F 40 00 66 0F 1F 84 00 00 00 00 00 4C 8B 0B 8B CE 48 C1 E1 04 49 03 C9 44 39 61 08 7C 3D 8B ' ..
        '53 08 8B C2 2B C6 FF C8 83 F8 01 41 0F 4D C0 85 C0 74 1B 2B D0 4C 63 C0 48 63 D2 48 C1 E2 04 49 03 ' ..
        'D1 49 C1 E0 04 E8 ?? ?? ?? ?? 8B 53 08 8D 42 FF 48 8B CB 89 43 08 E8 ?? ?? ?? ?? 49 63 4D 08 85 C9 ' ..
        '0F 84 ?? ?? ?? ?? 49 8B 45 00 45 33 E4 33 FF 33 DB 48 8B E9 39 30 41 0F 95 C7 90 4C 63 CF 48 FF C3 ' ..
        'FF C7 48 3B DD 7D 2D 49 8B 45 00 41 0F B6 D7 48 8D 0C 98 0F 1F 80 00 00 00 00 33 C0 44 39 31 0F 95 ' ..
        'C0 3B D0 75 0E FF C7 48 FF C3 48 83 C1 04 48 3B DD 7C E6 8B F7 41 2B F1 45 84 FF 74 23 45 3B E1 74 ' ..
        '1B 49 8B 4D 00 49 63 C4 4C 63 C6 49 C1 E0 02 4A 8D 14 89 48 8D 0C 81 E8 ?? ?? ?? ?? 44 03 E6 41 80 ' ..
        'F7 01 48 3B DD 7C 90 48 8B 9C 24 88 00 00 00 45 89 65 08 44 8B 64 24 78 41 83 EE 01 41 B8 01 00 00 ' ..
        '00 41 8B F6 0F 89 ?? ?? ?? ??',
        -- ... and those that fly
        '44 8B B5 E8 00 00 00 41 83 EE 01 0F 88 ?? ?? ?? ?? 4C 8D AD E0 00 00 00 41 8B F6 4C 89 AC 24 88 00 ' ..
        '00 00 0F 1F 40 00 0F 1F 84 00 00 00 00 00 4D 8B 4D 00 8B CE 48 C1 E1 04 49 03 C9 44 39 61 08 7C 40 ' ..
        '41 8B 55 08 8B C2 2B C6 FF C8 83 F8 01 41 0F 4D C0 85 C0 74 1C 2B D0 4C 63 C0 48 63 D2 48 C1 E2 04 ' ..
        '49 03 D1 49 C1 E0 04 E8 ?? ?? ?? ?? 41 8B 55 08 8D 42 FF 49 8B CD 41 89 45 08 E8 ?? ?? ?? ?? 49 63 ' ..
        '4F 08 85 C9 0F 84 ?? ?? ?? ?? 4C 8B AC 24 80 00 00 00 45 33 E4 33 FF 33 DB 49 8B 45 00 39 30 48 8B ' ..
        'F1 41 0F 95 C7 0F 1F 44 00 00 4C 63 CF 48 FF C3 FF C7 48 3B DE 7D 2D 49 8B 45 00 41 0F B6 D7 48 8D ' ..
        '0C 98 0F 1F 80 00 00 00 00 33 C0 44 39 31 0F 95 C0 3B D0 75 0E FF C7 48 FF C3 48 83 C1 04 48 3B DE ' ..
        '7C E6 8B EF 41 2B E9 45 84 FF 74 23 45 3B E1 74 1B 49 8B 4D 00 49 63 C4 4C 63 C5 49 C1 E0 02 4A 8D ' ..
        '14 89 48 8D 0C 81 E8 ?? ?? ?? ?? 44 03 E5 41 80 F7 01 48 3B DE 7C 90 4C 8B BC 24 80 00 00 00 45 89 ' ..
        '65 08 4C 8B AC 24 88 00 00 00 44 8B 64 24 78 41 83 EE 01 41 B8 01 00 00 00 41 8B F6 0F 89 ?? ?? ?? ' ..
        '??',
        write = function(ctx, ground, air)
            -- Each loop goes on to -1, so that the free places are looked through when there is no attacker, too. What
            -- removes a number from a list removes all that are not below the new one:
            local function keep_below(from, again, back, next)
                emit(ctx, from, '66 0F 1F 44 00 00',
                    '8B 44 24 78 39 01 0F 9C C0 3A D0 75 0E')       -- mov eax, [rsp+78h] / cmp [rcx], eax / setl al
                ctx[again] = 0xE5                                   -- that loop starts a byte earlier
                emit(ctx, back, '41 FF CE 41 B8 01 00 00 00',       -- dec r14d / mov r8d, 1
                    '41 8D 76 FF 0F 89', next)                      -- lea esi, [r14-1] / jns
            end
            emit(ctx, ground + 7, '41 8D 76 FF 0F 1F 44 00 00')     -- lea esi, [r14-1]
            emit(ctx, ground + 0x17, '0F 1F 00')
            emit(ctx, ground + 0x22, '66 0F 1F 84 00 00 00 00 00 85 F6 78 4F')      -- test esi, esi / js: no attacker
            emit(ctx, ground + 0x8A, '49 8B 45 00 44 39 20',        -- mov rax, [r13] / cmp [rax], r12d
                '41 0F 9C C7 45 33 E4 33 FF 33 DB 48 8B E9')        -- setl r15b
            keep_below(ground + 0xB8, ground + 0xD8, ground + 0x120, ground + 0x2B)
            emit(ctx, air + 7, '41 8D 76 FF 66 0F 1F 44 00 00')
            emit(ctx, air + 0x18, '0F 1F 00')
            emit(ctx, air + 0x23, '0F 1F 84 00 00 00 00 00 85 F6 78 53')
            emit(ctx, air + 0x8E, '4C 8B AC 24 80 00 00 00 49 8B 45 00 44 39 20',
                '41 0F 9C C7 45 33 E4 33 FF 33 DB 48 8B F1 0F 1F 40 00')
            keep_below(air + 0xC8, air + 0xE8, air + 0x138, air + 0x2B)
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

return rules('drilldozer_fix', FIXES)
