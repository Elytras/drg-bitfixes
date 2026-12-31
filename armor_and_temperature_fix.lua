-- bitfix/armor_and_temperature_fix.lua       for whoever hosts the game, or plays alone
--
-- Three slips in what blasts, cold and fire do to enemies and dwarves. Each of them works without the others. The host's
-- game counts all three, so as a guest you get what your host has.
--
-- cold on a hot enemy: an enemy that is hot, but no longer heated, cools down by itself, by 10 degrees a second, say. A
-- weak source of cold replaced that by its own 2 degrees, so in the cold it stayed hot longer. What warms a frozen enemy
-- already has the better of the two, and now cold on a hot one does, too:
--
--   541F  rate = min(-2, 10)   ->   rate = min(-2, -10)      only its size counts
--
-- armour plates: a blast or a wide shot takes the few plates nearest to it. When the list was full, a nearer plate took
-- the place of the first one that was farther away, not of the farthest, so a far plate could be hit and a near one
-- spared. And a blast counted plates that were broken already, which left fewer for the whole ones:
--
--   3A10, 3515, 9697  the first that is farther   ->   the farthest
--   938A              every plate                 ->   every plate with health left
--
-- fire after the plague: a dwarf who was on fire when they broke out of the plague's growth went on burning at normal
-- temperature, until they caught fire once more and that went out. Their temperature was set back by hand and the fire's
-- effect forgotten. Now it ends the way a fire does that goes out by itself:
--
--   88C0  state = normal; tell of it   ->   state = burning; look what the temperature makes of it (ends the effect, tells)
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "armor_and_temperature_fix: ...: patched at ..." for each of
--          the three.

local emit, target      -- both at the end of the file

-- n bytes of the game's code as they are, because they hold a field's offset.
local function code(ctx, at, n)
    local out = {}
    for i = 1, n do out[i] = ('%02X'):format(ctx[at + i - 1]) end
    return table.concat(out, ' ')
end

-- From the start of the plates' list in rcx to the farthest of them (18 bytes a round, the last of them the jump). The
-- distances are never less than 0, and such numbers compare as whole numbers, too. ebx, how many they are, is used up.
local function farthest(distance, size)
    return ('48 8B C1 8B 50 %02X 3B 51 %02X 48 0F 4F C8 48 83 C0 %02X FF CB 75 EE'):format(distance, distance, size)
end

local FIXES = {
    {
        what = 'cold on a hot enemy',
        -- UEnemyTemperatureComponent::TimerCallback: something cools it, and it is hot
        'F3 0F 10 83 ?? ?? ?? ?? 8B C8 0F 2F C6 89 44 24 50 76 6B 8B 83 ?? ?? ?? ?? 3B C8 0F 4E C1 89 44 ' ..
        '24 50 EB 5A',
        write = function(ctx, at)       -- eax = CoolingRate / neg eax / cmp ecx, eax / cmovle eax, ecx
            emit(ctx, at + 0x13, '8B 83', code(ctx, at + 0x15, 4), 'F7 D8 3B C8 0F 4E C1 66 90')
        end,
    },
    {
        what = 'armour plates',
        -- USimpleArmorDamageComponent, damage near a point: the list is full
        '8B D6 85 DB 7E 39 48 8B 45 10 48 8D 4D C0 48 85 C0 48 0F 45 C8 F3 0F 10 41 0C 0F 2F C2 77 0C FF ' ..
        'C2 48 83 C1 10 3B D3 7C EC EB 14 48 8B 07 48 89 01 43 0F B6 44 FC 08 88 41 08 F3 0F 11 51 0C',
        -- UArmorHealthDamageComponent, damage near a point: the list is full
        '41 8B D4 85 DB 7E 35 48 8B 45 30 48 8D 4D F0 48 85 C0 48 0F 45 C8 0F 1F 44 00 00 F3 0F 10 41 08 ' ..
        '0F 2F C6 77 0C FF C2 48 83 C1 0C 3B D3 7C EC EB 0B 48 8B 07 48 89 01 F3 0F 11 71 08',
        -- UArmorHealthDamageComponent, a blast: the list is full; and on to the next plate
        '33 C0 8B D0 85 DB 7E 32 48 8B 45 50 48 8D 4D 10 48 85 C0 48 0F 45 C8 66 90 F3 0F 10 41 08 0F 2F ' ..
        'C6 77 0C FF C2 48 83 C1 0C 3B D3 7C EC EB 0B 49 8B 06 48 89 01 F3 0F 11 71 08 48 8B 5C 24 70 49 ' ..
        '83 C6 28 48 83 C3 28 48 89 5C 24 70 48 3B 5D B0 0F 85 A3 FC FF FF',
        -- the same: where a plate begins, its name at [r14] and its health 8 bytes before
        '66 0F 1F 44 00 00 4D 8B 06 48 8D 54 24 38 49 8B 8F ?? ?? ?? ?? 45 33 C9 E8 ?? ?? ?? ?? 49 8B 87 ' ..
        '?? ?? ?? ?? 33 D2 41 8B 0E 48 8B B8 ?? ?? ?? ?? E8 ?? ?? ?? ?? 84 C0 0F 94 C1 41 83 7E 04 00 0F ' ..
        '95 C0 0A C1 0F 84 97 00 00 00 49 8B 1E',
        write = function(ctx, simple, health, blast, plate)
            assert(blast == plate + 0x30D)
            emit(ctx, simple, '48 8B 45 10 48 8D 4D C0 48 85 C0 48 0F 45 C8', farthest(0xC, 0x10),
                '0F 2F 51 0C 73 15 90')                 -- comiss xmm2, [rcx+0Ch] / jae: the new one is no nearer
            emit(ctx, health, '48 8B 45 30 48 8D 4D F0 48 85 C0 48 0F 45 C8', farthest(8, 0xC),
                '0F 2F 71 08 73 12 0F 1F 80 00 00 00 00')
            emit(ctx, blast, '85 DB 7E 36 48 8B 45 50 48 8D 4D 10 48 85 C0 48 0F 45 C8', farthest(8, 0xC),
                '0F 2F 71 08 73 0C 90')

            -- The test for health, and room for it: whether the name is None takes 15 bytes and not 21
            local none = plate + 0xE1
            emit(ctx, plate,
                '41 83 7E F8 00 0F 8E', blast + 0x3A,           -- cmp dword [r14-8], 0 / jle: the next plate
                code(ctx, plate + 6, 0x13), target(ctx, plate + 0x19),
                code(ctx, plate + 0x1D, 0x14), target(ctx, plate + 0x31),
                '34 01 0F B6 C0 41 0B 46 04 0F 84', none, '90') -- xor al, 1 / movzx eax, al / or eax, [r14+4] / jz
            ctx[blast + 0x52] = 0x9D                            -- the way back to the start of it, 6 bytes farther
        end,
    },
    {
        what = 'fire after the plague',
        -- UCharacterStateComponent of a dwarf held by the plague, its end: tell of the temperature, tell of the state
        '0F 2F 05 ?? ?? ?? ?? 76 3D 8B 83 74 01 00 00 48 8D 8B D8 00 00 00 F3 0F 11 8C 24 A0 00 00 00 48 ' ..
        '8D 94 24 A0 00 00 00 F3 0F 5C CA 89 83 70 01 00 00 F3 0F 11 8C 24 A4 00 00 00 E8 ?? ?? ?? ?? 0F ' ..
        'B6 83 ?? ?? ?? ?? 40 3A F8 48 8B BC 24 A8 00 00 00 74 1B 48 8D 8B E8 00 00 00 88 84 24 A0 00 00 ' ..
        '00 48 8D 94 24 A0 00 00 00 E8 ?? ?? ?? ?? 48 81 C4 90 00 00 00 5B C3',
        -- UPlayerTemperatureComponent: does he freeze, burn or stop burning at this temperature
        '40 53 48 83 EC 20 48 8B 81 A0 00 00 00 48 8B D9 80 B8 F0 00 00 00 03 0F 85 C1 00 00 00 48 89 7C ' ..
        '24 38 0F B6 B9 ?? ?? ?? ?? 40 84 FF 75 4D',
        write = function(ctx, at, look)
            ctx[at + 8] = 0x36                                  -- jbe to the next line: it starts 7 bytes earlier
            emit(ctx, at + 0x3F,
                '40 84 FF 48 8B BC 24 A8 00 00 00 74 22',       -- test dil, dil: the state before / restore rdi / jz
                'C6 83', code(ctx, at + 0x42, 4), '02',         -- mov byte [rbx+state], 2: he burns
                '48 8B CB E8', look,
                '0F 1F 84 00 00 00 00 00 0F 1F 84 00 00 00 00 00 0F 1F 00')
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

return rules('armor_and_temperature_fix', FIXES)
