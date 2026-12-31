-- bitfix/mission_looks_fix.lua
--
-- Four small things in missions that looked or sounded wrong. Only what you see and hear yourself changes, and each of
-- them works without the others.
--
-- falling meteor: who joined the game while a plagued meteor was falling heard its last sound too late. The time until
-- then was counted from when his game heard of the meteor. Now the time it has been falling already is taken off:
--
--   AB3B  wait = whole fall - last sound   ->   wait = whole fall - (last sound + time since it was sent)
--
-- oil shale: another player's oil shale tool sucked in the splinters from far away or from nowhere. How long that effect
-- is goes by where he melts the rock, which only his own game knows; the others took the middle of the world. Now they
-- take the place that was dug out:
--
--   86E2  from = tool.LastPlace   ->   from = the place that was dug out
--
-- drillevator: the glow of its middle engine came and went faster the more frames a second you have, by 0.4 % with each
-- of them. Now it goes by the time, as it did at 60 frames a second:
--
--   49C1  share = weight   ->   share = weight * seconds * 60
--
-- caretaker: when it changed how fast it turns it did so at once. The two ends of the smoothing were swapped:
--
--   60E8  speed = lerp(wanted, speed, seconds * 1.5)   ->   speed = lerp(speed, wanted, seconds * 1.5)
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "mission_looks_fix: ...: patched at ..." for each of the
--          four.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'falling meteor',
        -- APlagueMeteor::OnRep_DropInfo: how long its way is, worked out from what it had just worked out
        'F3 0F 10 87 60 02 00 00 F3 0F 5C 87 6C 02 00 00 F3 0F 10 8F 64 02 00 00 F3 0F 5C 8F 70 02 00 00 F3 ' ..
        '0F 59 C0 F3 0F 59 C9 F3 0F 58 D0 0F 57 C0 F3 0F 58 D1 0F 2E C2 77 09 0F 57 C0 F3 0F 51 C2 EB 08 0F ' ..
        '28 C2 E8 ?? ?? ?? ?? F3 0F 11 87 AC 02 00 00',
        -- ... the last key of the curve of its fall
        'F3 0F 10 74 24 30 45 33 F6 F3 0F 5C B7 B0 02 00 00 48 8B CF 4C 89 74 24 58 E8 ?? ?? ?? ??',
        -- ... and how long it has been falling, which is asked only for one that has landed
        'E8 ?? ?? ?? ?? 48 8D 8F C8 02 00 00 0F 28 F0 E8 ?? ?? ?? ?? 48 8B C8 0F 57 D2 0F 28 CE 0F 57 FF E8 ' ..
        '?? ?? ?? ??',
        write = function(ctx, way, wait, landed)
            emit(ctx, way, 'F3 0F 10 43 04 F3 0F 10 4B 08',         -- the way itself, instead of where from and where to
                'F3 0F 59 C0 F3 0F 59 C9 F3 0F 58 D0 F3 0F 58 D1',
                'F3 0F 51 C2 F3 0F 11 87 AC 02 00 00',              -- sqrtss xmm0, xmm2 / movss [rdi+2ACh], xmm0
                '48 8B CF E8', target(ctx, landed + 1),             -- mov rcx, rdi / call: how long it has been falling
                'F3 0F 58 87 B0 02 00 00 F3 0F 11 44 24 38',        -- addss xmm0, [rdi+2B0h] / movss [rsp+38h], xmm0
                '0F 1F 84 00 00 00 00 00 0F 1F 84 00 00 00 00 00 0F 1F 44 00 00')
            emit(ctx, wait + 9, 'F3 0F 5C 74 24 38 66 90')          -- subss xmm6, [rsp+38h]
        end,
    },
    {
        what = 'oil shale',
        -- AExtractorItem::All_SimulateDigBlock, somebody else's tool: the distance to its muzzle
        'FF 92 E0 07 00 00 4C 8B 05 ?? ?? ?? ?? 48 8D 55 F7 48 8B C8 4C 8B 08 41 FF 91 30 04 00 00 F3 0F 10 ' ..
        '87 40 05 00 00 F3 0F 10 8F 38 05 00 00 F3 0F 10 97 3C 05 00 00 F3 0F 5C 50 04 F3 0F 5C 40 08 F3 0F ' ..
        '5C 08',
        write = function(ctx, at)
            emit(ctx, at + 0x1E, 'F3 0F 10 46 08 F3 0F 10 0E F3 0F 10 56 04',       -- xmm0, xmm1, xmm2 = z, x, y at rsi
                '66 0F 1F 84 00 00 00 00 00 90')
        end,
    },
    {
        what = 'drillevator',
        -- ADeepScanElevator's tick: the heat, from the weight to the new heat
        '0F 28 CB EB 03 0F 57 C9 F3 0F 10 83 70 02 00 00 0F 2F F0 76 05 0F 57 C0 EB 08 0F 2F D8 77 03 0F 28 ' ..
        'C3 F3 0F 10 A3 74 02 00 00 0F 28 D3 F3 0F 5C D0 F3 0F 59 C1 0F 28 CB 0F 54 0D ?? ?? ?? ??',
        write = function(ctx, at)
            emit(ctx, at + 8, 'F3 0F 10 83 70 02 00 00 F3 0F 59 C7',                -- weight * seconds
                'B8 00 00 70 42 66 0F 6E D0 F3 0F 59 C2',                           -- * 60.0
                'F3 0F 5D C3 F3 0F 5F C6',                                          -- from 0 to 1
                'F3 0F 10 A3 74 02 00 00 0F 28 D3 F3 0F 5C D0 F3 0F 59 C1 0F 28 CB')        -- as before
        end,
    },
    {
        what = 'caretaker',
        -- ACaretaker::Tick: how fast it turns
        '80 BB F0 00 00 00 03 0F 28 C7 48 63 93 6C 03 00 00 45 0F 57 C0 48 8B 83 78 03 00 00 F3 0F 10 B3 98 ' ..
        '03 00 00 F3 0F 59 05 ?? ?? ?? ?? F3 0F 5C 34 90 F3 0F 59 F0 F3 0F 58 34 90 F3 0F 11 B3 98 03 00 00 ' ..
        'F3 0F 59 F7 F3 0F 58 B3 9C 03 00 00 74 51',
        write = function(ctx, at)
            emit(ctx, at + 7, '48 63 93 6C 03 00 00 45 0F 57 C0 48 8B 83 78 03 00 00',      -- as before
                'F3 0F 10 8B 98 03 00 00 F3 0F 10 34 90',           -- movss xmm1, [rbx+398h] / movss xmm6, [rax+rdx*4]
                'F3 0F 5C F1 F3 0F 59 F7',                          -- subss xmm6, xmm1 / mulss xmm6, xmm7
                'F3 0F 59 35', target(ctx, at + 0x28),              -- mulss xmm6, [1.5]
                'F3 0F 58 F1')                                      -- addss xmm6, xmm1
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

return rules('mission_looks_fix', FIXES)
