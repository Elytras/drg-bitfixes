-- bitfix/stones_and_towers_host_fix.lua
--
-- Three small things about corrupted core stones and the lithophage's spore towers. Only the host needs it, and then it
-- works for everyone. Nobody else has to have it.
--
-- pillar places: the first pillar that shields a corrupted core stone rose out somewhere in the cave, but the later ones
-- only stood at the few spots right around the stone. The game looks up a few hundred places, and when a pillar is
-- due, keeps those that are in sight and free. But asking whether a place is free also took it, so after the first
-- pillar all of them were taken, by nothing. Now it only asks; a pillar that is there takes its own place, as before:
--
--   BB38  free(place, take = true)   ->   free(place, take = false)
--
-- beam to the pillar: guests didn't see (or hear) the beam with which the stone raises a pillar. The host showed it to
-- himself instead of telling everyone, as he does with the stone's other effects:
--
--   6009  ShowPillarSpawnEffects_Implementation(place)   ->   ShowPillarSpawnEffects(place)
--
-- worm pods: a spore tower's worm pods came up at the same spots every time. The dice for them were set to 0 before each
-- throw. Now they start from the processor's clock:
--
--   734C  dice = 0   ->   dice = clock
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "stones_and_towers_host_fix: ...: patched at ..." for each
--          of the three.

local emit, target      -- both at the end of the file

-- A text as the game has it in memory: two bytes for each letter, and a zero.
local function wide(text)
    return ((text .. '\0'):gsub('.', function(letter) return (' %02X 00'):format(letter:byte()) end))
end

local FIXES = {
    {
        what = 'pillar places',
        -- UCoreCorruptionPillarSpawnerComponent::CollectSpawnLocations: is this place in sight and free?
        '4D 8D 24 3F C6 44 24 38 00 4D 8B CD C6 44 24 30 00 49 8B D4 C6 44 24 28 01 48 89 4C 24 20 49 8B ' ..
        'CE E8 ?? ?? ?? ?? 84 C0 75',
        write = function(ctx, at) ctx[at + 0x18] = 0 end,
    },
    {
        what = 'beam to the pillar',
        -- ACoreCorruptionCrystal::OnPillarSpawned: where the pillar's stone is, and the call
        '48 8B 86 ?? ?? 00 00 48 8D 54 24 20 48 8B CB 0F 10 88 ?? ?? 00 00 0F 28 C1 0F 28 D1 0F C6 C1 AA F3 ' ..
        '0F 11 44 24 38 8B 44 24 38 89 44 24 28 48 8B 03 0F C6 D1 55 0F 14 CA F2 0F 11 4C 24 20 FF 90 ?? ' ..
        '?? 00 00 48 8B 8B',
        -- its Tick, where it does tell everyone of another effect: All_PlayKnockbackEffect
        '45 84 F6 74 20 48 8B CF E8 ?? ?? ?? ?? 48 8B 07 48 8B CF FF 90 60 01 00 00 8B 88',
        -- The names of the class's functions that tell everyone: ours is the one after that
        (wide 'All_PlayKnockbackEffect' .. wide 'All_ShowPillarSpawnEffects'):sub(2),
        write = function(ctx, at, tick)
            -- push rdi .. / mov rdx, [name] / .. / call FindFunctionChecked / .. / mov rax, [rbx+ProcessEvent]
            local tell = target(ctx, tick + 9)
            local TELL = { [0x0A] = 0x48, [0x0B] = 0x8B, [0x0C] = 0x15, [0x17] = 0xE8, [0x25] = 0x48, [0x26] = 0x8B, [0x27] = 0x83 }
            for offset, byte in pairs(TELL) do
                if ctx[tell + offset] ~= byte then return ('unknown code at %X: NOTHING written'):format(tell) end
            end
            local name, find = target(ctx, tell + 0x0D) + 8, target(ctx, tell + 0x18)
            local process = ('%02X %02X 00 00'):format(ctx[tell + 0x28], ctx[tell + 0x29])
            local stone, place = ctx[at + 3] | ctx[at + 4] << 8, ctx[at + 0x12] | ctx[at + 0x13] << 8
            emit(ctx, at,
                ('48 8B 86 %02X %02X 00 00'):format(stone & 0xFF, stone >> 8),      -- mov rax, [rsi+stone]
                ('0F 10 80 %02X %02X 00 00'):format(place & 0xFF, place >> 8),      -- movups xmm0, [rax+place]
                '0F 11 44 24 20 48 8B CB 48 8B 15', name,       -- movups [rsp+20h], xmm0 / mov rcx, rbx / mov rdx, [name]
                'E8', find,                                     -- call FindFunctionChecked
                '48 8B CB 48 8B D0 4C 8D 44 24 20 48 8B 03',    -- mov rcx, rbx / mov rdx, rax / lea r8, [rsp+20h] / mov rax, [rbx]
                'FF 90', process,                               -- call [rax+ProcessEvent]
                'EB 0C 0F 1F 40 00 0F 1F 40 00 0F 1F 40 00')    -- jmp to the end
        end,
    },
    {
        what = 'worm pods',
        -- APlagueInfectionNode, a new wave of pods: how many, and the dice
        '41 8B DD 33 D2 4C 89 6C 24 48 48 8D 4C 24 70 4C 89 6C 24 70 44 8D 24 33 48 C7 44 24 78 01 00 00 00 E8',
        write = function(ctx, at)
            emit(ctx, at + 3,
                '0F 31 89 44 24 4C 33 D2',                  -- rdtsc / mov [rsp+4Ch], eax / xor edx, edx
                '48 8D 4C 24 70 4C 89 29 44 8D 24 33',      -- lea rcx, [rsp+70h] / mov [rcx], r13 / lea r12d, [rbx+rsi]
                '48 C7 44 24 78 01 00 00 00 90')            -- mov qword [rsp+78h], 1 / nop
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

return rules('stones_and_towers_host_fix', FIXES)
