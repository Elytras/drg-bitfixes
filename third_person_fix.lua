-- bitfix/third_person_fix.lua
--
-- Two slips that show when you see your own dwarf from outside (in the space rig, for instance). Only your own screen
-- changes, and each of the two works without the other.
--
-- gamepad camera: at half the gamepad sensitivity the camera went up and down at a quarter of the speed, and at twice
-- the sensitivity four times as fast; while you lie on the ground, sideways too. The stick's turn is multiplied by the
-- sensitivity and the stick's curve once, for all cameras, and in these three places it was once more:
--
--   F7CC  mulss xmm3, xmm14   ->   nop        lying, sideways
--   F98B  mulss xmm9, xmm14   ->   nop        lying, up and down
--   FA55  mulss xmm9, xmm14   ->   nop        third person, up and down
--
-- stopping after a turn: a dwarf who had turned while he walked stood in his old heading when he stopped, and turned into
-- place for about a second. While he stands, his body stays behind when you turn him, up to an angle; how far he has
-- turned is the difference to the heading of the frame before. But that heading was only kept in frames in which he
-- stands, so the first one after a walk took the whole walk for a turn on the spot. Now it is kept while he walks, too:
--
--   75A9  if (moving) skip all of it; character = [rbx+2C8h]; if (!character) skip all of it
--   ->    character = [rbx+2C8h]; if (!character) skip all of it; if (moving) skip to 776D, which keeps the heading
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "third_person_fix: ...: patched at ..." for each of the
--          two.

local emit, target      -- both at the end of the file

local NOP5 = '0F 1F 44 00 00'

local FIXES = {
    {
        what = 'gamepad camera',
        -- APlayerCharacter's turn by the gamepad: lying, sideways / up and down; third person, up and down
        '48 8B C8 B2 02 E8 ?? ?? ?? ?? F3 0F 10 25 ?? ?? ?? ?? 0F 28 D8 0F 57 1D ?? ?? ?? ?? F3 41 0F 59 ' ..
        'DB F3 41 0F 59 DE F3 0F 59 DE F3 41 0F 59 DD F3 0F 59 DC 41 0F 2F DA 0F 28 C3',
        '48 8B 8B F8 0A 00 00 F2 0F 10 47 10 F3 0F 10 8B 60 0C 00 00 8B 47 18 F3 45 0F 59 CE F2 0F 11 45 ' ..
        '87 F3 44 0F 59 8B 58 0C 00 00 F3 45 0F 59 CD F3 44 0F 58 C8 41 0F 2F C9 76 07 F3 0F 11 4D 87',
        'F2 0F 10 87 90 01 00 00 F3 0F 10 8B 60 0C 00 00 8B BF 98 01 00 00 F3 45 0F 59 CE F2 0F 11 45 87 ' ..
        'F3 44 0F 59 8B 58 0C 00 00 F3 45 0F 59 CD F3 44 0F 58 C8 41 0F 2F C9 76 07 F3 0F 11 4D 87',
        write = function(ctx, sideways, lying, third)
            emit(ctx, sideways + 0x21, NOP5)
            emit(ctx, lying + 0x17, NOP5)
            emit(ctx, third + 0x16, NOP5)
        end,
    },
    {
        what = 'stopping after a turn',
        -- UPlayerTPAnimInstance::NativeUpdateAnimation: the start of the part about the body that stays behind
        '40 38 B3 22 03 00 00 0F 85 ?? ?? ?? ?? 48 8B BB C8 02 00 00 48 85 FF 0F 84 ?? ?? ?? ?? 48 8B BF ' ..
        '30 01 00 00 48 85 FF 74 59 0F 10 8F C0 01 00 00 0F 10 87 80 01 00 00 0F C2 C1 04 0F 50 C0 0F 29 ' ..
        '4C 24 40',
        -- the end of that part: the heading is kept
        '48 8B 83 C8 02 00 00 0F 57 35 ?? ?? ?? ?? F3 0F 11 B3 60 04 00 00 48 8B B8 30 01 00 00 48 85 FF ' ..
        '74 59 0F 10 8F C0 01 00 00 0F 10 87 80 01 00 00 0F C2 C1 04 0F 50 C0 0F 29 4C 24 40 85 C0 74 2B ' ..
        '48 8D 54 24 30 48 8D 4C 24 40 0F 11 8F 80 01 00 00 E8 ?? ?? ?? ?? F2 0F 10 00 F2 0F 11 87 90 01 ' ..
        '00 00 8B 40 08 89 87 98 01 00 00 F2 0F 10 87 90 01 00 00 8B 87 98 01 00 00 EB 0E F2 0F 10 05 ?? ' ..
        '?? ?? ?? 8B 05 ?? ?? ?? ?? 89 44 24 38 48 8D 44 24 30 F2 0F 11 44 24 30 F2 0F 10 00 8B 40 08 F2 ' ..
        '0F 11 83 34 04 00 00 89 83 3C 04 00 00',
        write = function(ctx, at, keep)
            emit(ctx, at,
                '48 8B 83 C8 02 00 00 48 85 C0 0F 84', keep + 0xAD,             -- mov rax, [rbx+2C8h] / test / jz
                '40 38 B3 22 03 00 00 0F 85', keep + 0x16,                      -- cmp [rbx+322h], sil / jnz
                '48 8B B8 30 01 00 00')                                         -- mov rdi, [rax+130h]: its root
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

return rules('third_person_fix', FIXES)
