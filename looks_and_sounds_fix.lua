-- bitfix/looks_and_sounds_fix.lua
--
-- Five small things that looked or sounded wrong. Only what you see and hear yourself changes, and each of them works
-- without the others.
--
-- ice and vines: the ice on a frozen dwarf and the plague's vines were full-grown too early, after 0.64 of their 0.8
-- seconds, say. Their size is a curve over the seconds, but it was asked for the share of the time that has passed:
--
--   4472  size = curve(share) * scale   ->   size = curve(share * seconds) * scale
--
-- flying ore: a chunk of ore on its way to a team mate lost a quarter of its size at once and then grew back. Now it gets
-- smaller on its way:
--
--   24DB  size = share + 0.75 * (1 - share)   ->   size = 0.75 * share + (1 - share)
--
-- fragile plants: who walked through them flattened those ahead of him, not those he had come through. The game clears
-- the way since it last looked in steps, but counted them on from where he stands now. After a jump of more than three
-- times the reach it clears one place, and that was as far ahead as he had come; now it is where he stands:
--
--   5AB9  for step = 1, n do clear(here + way * step / n)   ->   for step = 1 - n, 0 do clear(here + way * step / n)
--
-- sliding down: sliding down a steep slope sounded like sliding on ice, and the sound made for it was never played:
--
--   BB65  sound = IceSliding   ->   sound = AudioSliding
--
-- shield hit: when your shield was hit while you hosted or played alone, its sound and the shake came twice, once from
-- the shield and once more from the hit. Now the shield alone tells of it, as it does for a guest:
--
--   2B84  damage = damage - absorbed; tell of the shield, twice   ->   damage = damage - absorbed; jmp over it
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "looks_and_sounds_fix: ...: patched at ..." for each of the
--          five.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'ice and vines',
        -- UDynamicMeshScaler's step: the share of the time that has passed, the curve, the size
        '48 8B 4E 18 0F 28 C7 F3 0F 5E 46 08 0F 28 CE 0F 57 D2 F3 0F 58 46 0C F3 0F 5D C8 F3 0F 11 4E 0C ' ..
        'E8 ?? ?? ?? ?? F3 0F 59 46 10 48 8B CE F3 0F 11 44 24 20 F3 0F 11 44 24 24 F3 0F 11 44 24 28',
        write = function(ctx, at)
            emit(ctx, at + 0x20,
                'F3 0F 59 4E 08 E8', target(ctx, at + 0x21),    -- mulss xmm1, [rsi+8]: the seconds / call the curve
                'F3 0F 59 46 10 48 8B CE',                      -- mulss xmm0, [rsi+10h] / mov rcx, rsi
                '0F C6 C0 00 0F 11 44 24 20 0F 1F 40 00')       -- shufps xmm0, xmm0, 0 / movups [rsp+20h], xmm0
        end,
    },
    {
        what = 'flying ore',
        -- AResourceChunk::Tick: the size of a chunk that flies to somebody else
        'F3 41 0F 5C F5 48 8B CF 48 8D 54 24 60 F3 0F 59 35 ?? ?? ?? ?? F3 41 0F 58 F5 0F 28 C6 0F 28 CE ' ..
        'F3 0F 59 87 80 02 00 00 F3 0F 59 8F 84 02 00 00 F3 0F 59 B7 88 02 00 00',
        write = function(ctx, at)
            -- push rdi / pop rcx, a byte shorter than mov rcx, rdi / lea rdx, [rsp+60h] / mulss xmm13, [0.75]
            emit(ctx, at + 5, '57 59 48 8D 54 24 60 F3 44 0F 59 2D', target(ctx, at + 0x11))
        end,
    },
    {
        what = 'fragile plants',
        -- UFragileDebrisCleaner::TickComponent: how many steps, and the first of them
        'EB 34 F3 0F 10 0D ?? ?? ?? ?? F3 0F 58 C0 F3 41 0F 5E C1 F3 0F 2C E8 66 0F 6E C5 0F 5B C0 F3 0F ' ..
        '5E C8 F3 0F 59 F1 F3 0F 59 F9 F3 44 0F 59 C1 3B EF 7C 76 0F 1F 00',
        write = function(ctx, at)
            ctx[at + 1] = 0x2D                              -- the one step after a jump goes through the next line, too
            emit(ctx, at + 0x2F, '2B FD 7F 76 31 ED 90')    -- sub edi, ebp / jg: no step at all / xor ebp, ebp
        end,
    },
    {
        what = 'sliding down',
        -- UWalkingStateComponent: the sound of a slope that is too steep starts
        '48 81 C1 B0 00 00 00 4C 8B 83 C0 00 00 00 48 8B 93 20 01 00 00 C6 44 24 78 01 4C 8B 09 4D 8B 80 ' ..
        '30 01 00 00 C6 44 24 70 01',
        write = function(ctx, at) ctx[at + 0x11] = 0x18 end,
    },
    {
        what = 'shield hit',
        -- UHealthComponent, a hit on somebody with a shield: what the shield took off is told
        '48 8D 8F 70 01 00 00 F3 0F 11 B4 24 F0 00 00 00 48 8D 94 24 F0 00 00 00 F3 0F 5C FE E8 ?? ?? ?? ' ..
        '?? 48 8B 07 48 8B CF FF 90 D0 04 00 00 48 8D 8F 60 01 00 00 F3 0F 11 84 24 F0 00 00 00 48 8D 94 ' ..
        '24 F0 00 00 00 E8 ?? ?? ?? ??',
        write = function(ctx, at) emit(ctx, at, 'F3 0F 5C FE EB 44') end,       -- subss xmm7, xmm6 / jmp to the end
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

return rules('looks_and_sounds_fix', FIXES)
