-- bitfix/meteor_fix.lua
--
-- Four slips around the plagued meteors and the rock crackers that open them. The host's game decides all of this, so
-- the host needs the file (or you, when you play alone). Each of the four works without the others.
--
-- near the Drilldozer: on an Escort Duty a meteor could come down 6 m from the Drilldozer. The game has a distance made
-- for it, 10 to 20 m, but read the one to important places twice. Now it keeps at least the 10 m:
--
--   E93B  far = [spawner+2F8h] (important places)   ->   far = [spawner+2F0h] (the Drilldozer, the smaller number)
--
-- steep ground: the rock crackers stood on ground of up to 45 degrees, as steep as a meteor may lie. Their own limit of
-- 35 degrees was read nowhere:
--
--   3820  crackers.ground = meteor.Positioning   ->   crackers.ground = meteor.RockCrackerPodPositioning
--
-- yellow lights: a damaged rock cracker's lights stayed yellow until it was repaired completely. They are to be green
-- from 80 % on, but the game compared the share of health with what was too much of the last bit of repair, which is
-- nothing until the end:
--
--   C866  share = too much   ->   share = (greatest health - damage) / greatest health
--
-- opened by itself: a meteor sometimes broke open with no rock cracker coming, because the game had found no two places
-- for them. They have to stand 4 m from each other, but the first place counted at once as something important with a
-- radius of 4 m, and the next had to keep another 4 m from that. The game also looked for places 3 m from important
-- things and then refused those nearer than 4 m, and stopped looking after ten, which often lie together:
--
--   64B0  look 3 m from important things, stop at ten   ->   look 4 m from them, don't stop
--   425A  take the place; 4 m around it are important   ->   take the place
--   4435  send a cracker to each place   ->   4 m around each place are important; send a cracker to it
--
-- The new lines for the lights stand where the game puts together a line for its log, which the shipped game never
-- writes.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "meteor_fix: ...: patched at ..." for each of the four.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'near the Drilldozer',
        -- APlagueMeteorSpawner, a place for a meteor in an escort: is the Drilldozer far enough away?
        'F3 0F 10 65 BF 8B 40 08 F3 41 0F 10 8C 24 F8 02 00 00 0F C6 C0 55 F3 0F 5C D8 89 45 EF 0F 28 C4 F3 ' ..
        '0F 59 D2 F3 0F 5C 45 EF F3 0F 59 C9 F3 0F 59 DB F3 0F 59 C0 F3 0F 58 DA F3 0F 58 D8 0F 2F CB 0F 87 ' ..
        '?? ?? ?? ??',
        write = function(ctx, at) ctx[at + 0xE] = 0xF0 end,
    },
    {
        what = 'steep ground',
        -- APlagueMeteor::DropRockCrackerPods: what the finder of places is given
        '48 89 B3 B0 02 00 00 48 8B 86 88 02 00 00 F3 0F 11 B3 54 02 00 00 F3 0F 58 F6 66 41 0F 6E C6 0F 5B ' ..
        'C0 48 89 83 40 02 00 00 48 89 AB 48 02 00 00 F3 0F 11 B3 58 02 00 00 F3 0F 11 83 08 03 00 00 F3 0F ' ..
        '11 BB 50 02 00 00',
        write = function(ctx, at) emit(ctx, at + 0xA, '60 03') end,
    },
    {
        what = 'yellow lights',
        -- ARockCrackerPod::OnRepairTick, from the healing to the question whether the lights turn green
        '48 8B 89 E8 02 00 00 F3 0F 10 8B 2C 03 00 00 48 8B 01 FF 90 18 04 00 00 80 BB 20 03 00 00 00 0F 28 ' ..
        'F0 75 1A 0F 2F B3 28 03 00 00',
        -- ADropRockCrackerPodsSpawner, too few places: a line for the log, up to its end
        'BA 2C 00 00 00 4C 89 6C 24 40 48 8D 4C 24 40 48 C7 44 24 48 00 00 00 00 E8 ?? ?? ?? ?? 8B 54 24 48 ' ..
        '8D 42 2C 89 44 24 48 3B 44 24 4C 7E 0A 48 8D 4C 24 40 E8 ?? ?? ?? ?? 48 8B 4C 24 40 4C 8D 05 ?? ?? ' ..
        '?? ?? 41 B9 2C 00 00 00 B8 3F 00 00 00 41 8B D1 66 89 44 24 20 E8 ?? ?? ?? ?? 44 8B 0D ?? ?? ?? ?? ' ..
        '48 8D 05 ?? ?? ?? ?? F3 0F 10 15 ?? ?? ?? ?? BA FF FF FF FF 48 8B 0D ?? ?? ?? ?? 48 89 44 24 30 48 ' ..
        '8D 44 24 40 C6 44 24 28 01 48 89 44 24 20 E8 ?? ?? ?? ?? 48 8B 4C 24 40 48 85 C9 74 05 E8 ?? ?? ?? ' ..
        '??',
        -- where the damage and the greatest health are: UHealthComponent::Heal and UFriendlyHealthComponent's constructor
        'F3 44 0F 10 8B B0 01 00 00 44 0F 2F CE 0F 86 ?? ?? 00 00 83 BB C0 01 00 00 01',
        'C7 83 74 02 00 00 00 00 C8 42 C7 83 78 02 00 00 00 00 80 3F C7 83 7C 02 00 00 00 00 80 3F',
        write = function(ctx, at, line)
            local log = target(ctx, line + 0x93)
            if ctx[log] ~= 0xC2 then return 'the game writes that line of its log: NOTHING written' end
            local share = emit(ctx, line, 'E9', line + 166)
            emit(ctx, share,
                '48 8B 8B E8 02 00 00',                             -- mov rcx, [rbx+2E8h]: its health
                'F3 0F 10 81 74 02 00 00 0F 28 F0',                 -- movss xmm0, [rcx+274h] / movaps xmm6, xmm0
                'F3 0F 5C B1 B0 01 00 00 F3 0F 5E F0',              -- subss xmm6, [rcx+1B0h] / divss xmm6, xmm0
                '80 BB 20 03 00 00 00 C3')                          -- cmp byte [rbx+320h], 0: green already? / ret
            emit(ctx, at + 0x18, 'E8', share, '0F 1F 44 00 00')
        end,
    },
    {
        what = 'opened by itself',
        -- ADropRockCrackerPodsSpawner::BeginPlay
        '40 53 48 83 EC 20 48 8B D9 E8 ?? ?? ?? ?? C7 83 5C 02 00 00 00 00 96 43 48 83 C4 20 5B C3',
        -- ... and once places are found: one of them is taken
        '48 8B 06 48 8B CE FF 90 60 01 00 00 48 8B C8 E8 ?? ?? ?? ?? 48 85 C0 74 40 41 0F 28 D2 48 8D 54 24 ' ..
        '50 48 8B C8 E8 ?? ?? ?? ?? EB 2D',
        -- ... and a cracker is sent there
        'E8 ?? ?? ?? ?? 48 8B 4C 24 70 4C 8D 45 A0 4C 8B C8 4C 89 6C 24 28 48 8B D3 48 89 74 24 20 E8 ?? ?? ' ..
        '?? ??',
        write = function(ctx, begin, taken, send)
            emit(ctx, begin,
                'C7 81 5C 02 00 00 00 00 C8 43',                    -- mov dword [rcx+25Ch], 400.0
                'C6 81 6A 02 00 00 00',                             -- mov byte [rcx+26Ah], 0: StopAtEnoughMatches
                'E9', target(ctx, begin + 0xA))                     -- jmp to what every finder does
            local important = target(ctx, taken + 0x26)
            emit(ctx, taken, 'EB 57',                               -- jmp to the next place
                '48 8D 55 A0 48 8B 4C 24 70',                       -- lea rdx, [rbp-60h]: the place / mov rcx, [rsp+70h]
                'B8 00 00 C8 43 66 0F 6E D0 E8', important,         -- mov eax, 400.0 / movd xmm2, eax
                '48 8D 45 10 48 8B 4C 24 70',                       -- lea rax, [rbp+10h] / mov rcx, [rsp+70h]
                'E9', send + 0xA)
            emit(ctx, send + 5, 'E9', taken + 2)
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

return rules('meteor_fix', FIXES)
