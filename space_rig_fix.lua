-- bitfix/space_rig_fix.lua
--
-- Five small slips that show in the space rig. Only what you see, hear and save yourself changes, and each of them works
-- without the others.
--
-- mission control: a line meant for you alone (about a promotion, say) could be said again a moment after it was said.
-- Such a line has a chance and a time in which it is not repeated. Whoever won the roll was not asked for the time, and
-- whoever lost it was told all the same once the time was over. Now both have to hold, as for the lines the whole team
-- hears:
--
--   A032  ja A047 (say it, whenever it was said last)   ->   jb A099 (the roll is lost: say nothing)
--
-- bartender's tip: a tip that took your last credit was not counted in your statistics. The game asked whether something
-- is left after it; now it asks whether you could pay it all:
--
--   B1D0  left = pay(tip); if (left) count(tip)   ->   if (credits >= tip) count(tip) after pay(tip)
--
-- save slots: a new save slot is given the first free number, but the search stopped one number too early, so your second
-- slot got the number of the first. Slots you have already keep theirs:
--
--   6C8C  lea edx, [rdi-1] (the last number tried)   ->   lea edx, [rdi]
--
-- nearest thing: of two things you can use that stand behind one another the farther one was offered. The list of what is
-- in reach is sorted with the greater distance first, and the game takes the first:
--
--   D244  comiss xmm8, xmm2 (A is farther than B)   ->   comiss xmm2, xmm8 (A is nearer than B)
--
-- platform gun: the equipment terminal has lines for its upgrades "Less fall damage" and "Bug repellant", but never
-- showed them. It asks every upgrade for its type, and these two do not tell theirs: their class lacks an answer of its
-- own and gives the one that means "none". Its table of functions gets one that gives the type:
--
--   D590  mov al, 0FFh / ret   ->   movzx eax, byte [rcx+158h] / ret
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "space_rig_fix: ...: patched at ..." for each of the five.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'mission control',
        -- UCommunicationComponent::MissionShoutLocally: the roll, the question for the time, whether it has lines at all
        'FF 15 ?? ?? ?? ?? F3 0F 10 43 3C 25 FF 7F 00 00 66 0F 6E C8 0F 5B C9 F3 0F 5E 0D ?? ?? ?? ?? 0F ' ..
        '2F C1 77 13 48 8B 8D 90 0B 00 00 48 8B D3 E8 ?? ?? ?? ?? 84 C0 75 52 83 7B 48 00 7E 4C',
        write = function(ctx, at) emit(ctx, at + 0x22, '72 65') end,
    },
    {
        what = "bartender's tip",
        -- ASpaceRigBar::PayTip, from the save game on
        '48 8B C8 E8 ?? ?? ?? ?? 48 85 C0 74 3F 8B D7 48 8B C8 E8 ?? ?? ?? ?? 85 C0 74 31 48 85 DB 74 2C ' ..
        '0F 29 74 24 20 66 0F 6E F7 0F 5B F6 E8 ?? ?? ?? ?? 4C 8B 83 70 0A 00 00 48 8B CB 48 8B 50 68 0F ' ..
        '28 DE E8 ?? ?? ?? ?? 0F 28 74 24 20 48 8B 5C 24 40 48 83 C4 30 5F C3',
        write = function(ctx, at)
            local pay, stats, count = target(ctx, at + 0x13), target(ctx, at + 0x2D), target(ctx, at + 0x43)
            emit(ctx, at + 0xD,
                '33 C9 39 B8 E0 05 00 00 48 0F 4C D9',          -- xor ecx, ecx / cmp [rax+5E0h], edi / cmovl rbx, rcx
                '8B D7 48 8B C8 E8', pay,                       -- mov edx, edi / mov rcx, rax
                '48 85 DB 74 24',                               -- test rbx, rbx / jz: no player, or he could not pay it
                'E8', stats, '4C 8B 83 70 0A 00 00 48 8B CB',   -- mov r8, [rbx+0A70h] / mov rcx, rbx
                '48 8B 50 68 F3 0F 2A DF E8', count,            -- mov rdx, [rax+68h] / cvtsi2ss xmm3, edi
                '0F 1F 84 00 00 00 00 00')
        end,
    },
    {
        what = 'save slots',
        -- UFSDSaveGame::GetAvailableUserSlotIndex: the search through the numbers that are taken
        '8D 57 FF 4C 8B 64 24 70 85 FF 74 27 48 63 C7 49 8D 0C 87 90 49 8B C7 4C 3B F9 74 17 39 18 74 0B ' ..
        '48 83 C0 04 48 3B C1 75 F3 EB 08 FF C3 3B DA 76 E3 8B DA',
        write = function(ctx, at) ctx[at + 2] = 0x00 end,
    },
    {
        what = 'nearest thing',
        -- The order of two things in reach: the end of the two distances' sums, and which of them is less
        'F3 0F 59 C0 F3 44 0F 58 C6 0F 28 74 24 50 F3 0F 58 D1 F3 0F 58 D0 44 0F 2F C2 44 0F 28 44 24 30 ' ..
        '0F 97 C0 48 8B 74 24 78 48 83 C4 60 5F C3',
        write = function(ctx, at) emit(ctx, at + 0x16, '41 0F 2F D0') end,
    },
    {
        what = 'platform gun',
        -- UPlatformGunUpgrade::GetUpgradedValue, which asks for its class; and a function that gives the byte at 158h
        'E8 ?? ?? ?? ?? 4C 8B CE 40 88 6C 24 20 4C 8B C0 48 8D 4C 24 40 48 8B D3 E8 ?? ?? ?? ?? E8 ?? ?? ' ..
        '?? ??',
        '0F B6 81 58 01 00 00 C3',
        write = function(ctx, at, gives_type)
            local function lea(from)                            -- where a lea rax, [rip+...] leads
                return ctx[from] == 0x48 and ctx[from + 1] == 0x8D and ctx[from + 2] == 0x05 and target(ctx, from + 3)
            end
            -- from its class to the constructor, from there to the table of functions, and to the one for the type:
            local make = lea(target(ctx, at + 1) + 0x65)
            local slot, old = make and lea(make + 0x19), 0
            if not slot then return 'the class is not made as it was: NOTHING written' end
            for i = 0, 7 do old = old | ctx[slot + 0x278 + i] << 8 * i end
            if ctx[old] ~= 0xB0 or ctx[old + 1] ~= 0xFF then return 'the class gives something else: NOTHING written' end
            for i = 0, 7 do ctx[slot + 0x278 + i] = gives_type >> 8 * i & 0xFF end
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

return rules('space_rig_fix', FIXES)
