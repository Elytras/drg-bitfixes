-- bitfix/gear_fix.lua
--
-- Five slips in what you carry. Only your own game changes, and each of them works without the others.
--
-- flask: the flask of Liquid Courage, put away while it still came up, stayed out of sight the next time you took it
-- in hand. The game notes that it comes up and takes that back once it is there, but putting it away calls that off:
--
--   641A  putting away: owner's timer = none   ->   putting away: owner's timer = none; comes up = false
--
-- flares: a press of the flare key in the short pause after a throw counted as a throw (in the tutorial, say), though
-- no flare went:
--
--   B4C6  if (pause is over) throw; tell of a throw   ->   if (pause is over) { throw; tell of a throw }
--
-- flame wall: the flamethrower's wall of fire leaned to the left of where you aimed, by half the width of a flame.
-- The flames stand in a row, laid out from the middle:
--
--   99BF  place = i - count / 2   ->   place = i - count / 2 + 1 / 2
--
-- clip: below ten frames a second what the clip of a flamethrower, minigun or plasma carbine shows swung to and fro
-- past what is in it. Each frame it goes ten times the frame's seconds of the way there, now at most all of the way:
--
--   DDD9  share = seconds * 10   ->   share = min(seconds * 10, 1)
--
-- ammo bar: the ammunition bar that your team sees beside your name left out your grenades. The game adds up five
-- kinds of things, but asks for each by its number key, and grenades have none:
--
--   81AE  thing = item(kind)   ->   thing = kind is grenades ? grenades : item(kind)
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "gear_fix: ...: patched at ..." for each of the five.

local emit, target      -- both at the end of the file

-- Where the constant 1.0 stands near another one of the game's constants.
local function one(ctx, near)
    for distance = 4, 0x400, 4 do
        for _, at in ipairs { near - distance, near + distance } do
            if ctx[at] == 0 and ctx[at + 1] == 0 and ctx[at + 2] == 0x80 and ctx[at + 3] == 0x3F then return at end
        end
    end
end

local FIXES = {
    {
        what = 'flask',
        -- AMissionDrinkItem, put away: the timer is forgotten, then on the host the sip
        '33 C0 48 89 83 D8 03 00 00 80 BB F0 00 00 00 03 75 15 38 83 80 04 00 00 74 0D 88 83 80 04 00 00 ' ..
        '48 89 83 78 04 00 00 48 8B 5C 24 30',
        write = function(ctx, at)
            emit(ctx, at,
                '33 C0 48 89 83 D8 03 00 00 48 8D B3 80 04 00 00',      -- as before / lea rsi, [rbx+480h]
                '88 46 01 80 BB F0 00 00 00 03 75 0A',                  -- mov [rsi+1], al: does not come up / host?
                '38 06 74 06 88 06 48 89 46 F8 90')                     -- the sip as before, from rsi on
        end,
    },
    {
        what = 'flares',
        -- APlayerCharacter::ThrowFlare: is one left / is the pause over / jb to where it is told
        '83 BB 40 02 00 00 00 0F 8E CE 00 00 00 0F 57 C0 0F 2F 83 44 02 00 00 0F 82 A6 00 00 00',
        write = function(ctx, at) emit(ctx, at + 0x19, 'C6') end,       -- jb to the end
    },
    {
        what = 'flame wall',
        -- AFlameWallProjectile::Tick: a flame's place in the row
        '66 0F 6E 86 F0 03 00 00 41 B5 01 48 8B 8E 30 01 00 00 66 0F 6E F3 0F 5B F6 0F 5B C0 F3 41 0F 59 ' ..
        'C3 F3 0F 5C F0 F3 41 0F 59 F1 F3 0F 59 F7',
        write = function(ctx, at)
            emit(ctx, at,
                'F3 0F 2A 86 F0 03 00 00 41 B5 01',             -- cvtsi2ss xmm0, [rsi+3F0h]: count / mov r13b, 1
                '48 8B 8E 30 01 00 00 F3 0F 2A F3',             -- mov rcx, [rsi+130h] / cvtsi2ss xmm6, ebx: i
                'F3 41 0F 59 C3 F3 0F 5C F0',                   -- mulss xmm0, xmm11, which is 0.5 / subss xmm6, xmm0
                'F3 41 0F 58 F3 90')                            -- addss xmm6, xmm11
        end,
    },
    {
        what = 'clip',
        -- UAmmoDrivenWeaponAnimInstance::NativeUpdateAnimation
        '0F B6 81 50 03 00 00 F3 0F 59 35 ?? ?? ?? ?? 88 83 C8 02 00 00 8B 81 28 03 00 00 89 83 CC 02 00 ' ..
        '00 0F B6 81 4D 07 00 00 88 83 C0 02 00 00 66 0F 6E 91 A0 06 00 00 66 0F 6E 81 84 06 00 00 F3 0F ' ..
        '10 8B C4 02 00 00 0F 5B D2 0F 5B C0 F3 0F 5E D0 F3 0F 5C D1 F3 0F 59 D6 F3 0F 58 D1 F3 0F 11 93 ' ..
        'C4 02 00 00',
        write = function(ctx, at)
            local ten = target(ctx, at + 0xB)
            local at_one = one(ctx, ten)
            if not at_one then return 'no 1.0 found: NOTHING written' end
            emit(ctx, at,
                '8A 81 50 03 00 00 F3 0F 59 35', ten,           -- mov al, [rcx+350h] / mulss xmm6, [10.0]
                'F3 0F 5D 35', at_one,                          -- minss xmm6, [1.0]
                '88 83 C8 02 00 00 8B 81 28 03 00 00 89 83 CC 02 00 00',
                '8A 81 4D 07 00 00 88 83 C0 02 00 00',
                'F3 0F 2A 91 A0 06 00 00 F3 0F 2A 81 84 06 00 00',      -- cvtsi2ss: what is in it, and its size
                'F3 0F 10 8B C4 02 00 00 F3 0F 5E D0 F3 0F 5C D1',
                'F3 0F 59 D6 F3 0F 58 D1 F3 0F 11 93 C4 02 00 00')
        end,
    },
    {
        what = 'ammo bar',
        -- AFSDPlayerController::Tick, once a second: the sum over a list of five kinds
        '48 8D 1D ?? ?? ?? ?? 44 0F 29 4C 24 30 4C 8D 3D ?? ?? ?? ?? 45 0F 57 C0 C7 45 67 00 00 00 00 0F ' ..
        '57 F6 0F B6 13 49 8B CE E8 ?? ?? ?? ?? 48 85 C0 74 1B 4C 8B 00 48 8D 55 67 48 8B C8 41 FF 90 60 ' ..
        '07 00 00 F3 44 0F 58 45 67 F3 0F 58 F0 48 FF C3 49 3B DF 75 CD',
        -- UPlayerRejoinState, everything a player carries is kept: the inventory, and its grenades
        '49 8B 8E 40 0B 00 00 48 8B B1 68 02 00 00 49 8B CE E8 ?? ?? ?? ?? 48 85 F6 0F 84 E4 00 00 00',
        write = function(ctx, at, keeps)
            local kinds, grenades = target(ctx, at + 3), ('%02X %02X'):format(ctx[keeps + 0xA], ctx[keeps + 0xB])
            for i = 0, 4 do
                if ctx[kinds + i] ~= i then return 'the list is not 0 to 4: NOTHING written' end
            end
            emit(ctx, at,
                '33 DB 89 5D 67 66 90 44 0F 29 4C 24 30',       -- xor ebx, ebx / mov [rbp+67h], ebx / as before
                '45 0F 57 C0 0F 57 F6',                         -- xorps xmm8, xmm8 / xorps xmm6, xmm6
                '8B D3 49 8B CE E8', target(ctx, at + 0x29),    -- mov edx, ebx / mov rcx, r14 / call item(kind)
                '83 FB 04 75 07 49 8B 86', grenades, '00 00',   -- cmp ebx, 4 / jne / mov rax, [r14+268h]
                '48 85 C0 74 19 48 91 48 8D 55 67 48 8B 01',    -- test rax, rax / jz / xchg rcx, rax / as before
                'FF 90 60 07 00 00 F3 44 0F 58 45 67 F3 0F 58 F0',
                'FF C3 83 FB 05 72 C5 66 0F 1F 44 00 00')       -- inc ebx / cmp ebx, 5 / jb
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

return rules('gear_fix', FIXES)
