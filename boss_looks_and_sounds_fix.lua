-- bitfix/boss_looks_and_sounds_fix.lua
--
-- Three things that looked or sounded wrong with bosses and with the rival facility. Only what you see and hear yourself
-- changes, and each of them works without the others.
--
-- tentacle reach: the tentacles on which the Walking Plagueheart goes were meant to reach farther the faster he is, up to
-- three times as far. The game worked out how far and gave it only to a line for the debug screen, which the shipped game
-- leaves out. Now the effect gets it, as it gets their speed. The code takes the room of what built another such line:
--
--   C0B2  line = "Velocity: " .. speed; reach = curve(speed)   ->   effect.reach = curve(speed)
--
-- search light: the light of a BET-C that you have repaired was all but black. It took the colour (1, 1, 1) of 255 for
-- white:
--
--   7B12  colour = (1, 1, 1)   ->   colour = (255, 255, 255)
--
-- shots flying past: who played alone or hosted never heard the shots of the rival facility's turrets and tentacles fly
-- past his head. The game looks for a shot that comes by where it moves it after the host's, which only a guest does. Now
-- a host does the same, for himself:
--
--   E784  shot->TickOnServer(seconds)   ->   shot->TickOnServer(seconds); shot->AProjectileBase::TickOnClient(seconds)
--
-- (That moves the shot by what is left between here and the host's place, which is nothing on the host's own machine. The
-- new code takes the room of a function of the game that does nothing.)
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "boss_looks_and_sounds_fix: ...: patched at ..." for each of
--          the three.
--
local emit, target      -- both at the end of the file

-- The game has some functions that only built a line for the debug screen, which the shipped game leaves out: nobody needs
-- them. `length` is their line's and `next` the code behind them, which tell one from another. They give their stack back
-- as they took it, so new code that takes as much has room there, from the fifth byte on; the function itself becomes a ret.
local function only_a_line(length, next)
    return (('48 83 EC 58 33 C0 48 8D 4C 24 40 48 89 44 24 40 48 89 44 24 48 8D 50 LL E8 ?? ?? ?? ?? 8B 54 24 48 8D 42 LL ' ..
        '89 44 24 48 3B 44 24 4C 7E 0A 48 8D 4C 24 40 E8 ?? ?? ?? ?? 48 8B 4C 24 40 4C 8D 05 ?? ?? ?? ?? 41 B9 LL 00 ' ..
        '00 00 B8 3F 00 00 00 41 8B D1 66 89 44 24 20 E8 ?? ?? ?? ?? 44 8B 0D ?? ?? ?? ?? 48 8D 05 ?? ?? ?? ?? F3 0F ' ..
        '10 15 ?? ?? ?? ?? BA FF FF FF FF 48 8B 0D ?? ?? ?? ?? 48 89 44 24 30 48 8D 44 24 40 C6 44 24 28 01 48 89 44 ' ..
        '24 20 E8 ?? ?? ?? ?? 48 8B 4C 24 40 48 85 C9 74 05 E8 ?? ?? ?? ?? 48 83 C4 58 C3 CC CC CC CC CC ' .. next)
        :gsub('LL', ('%02X'):format(length)))
end

local FIXES = {
    {
        what = 'tentacle reach',
        -- UTentacleManagerComponent::TickComponent: "Velocity: " starts
        '45 33 E4 48 8D 4D 07 4C 89 65 07 4C 89 65 0F 41 8D 54 24 0B E8 ?? ?? ?? ?? 8B 55 0F 44 8B 75 13 8D 5A 0B',
        -- the curve of the reach at the speed, for nobody; and the curve of the speed is next
        '49 8D 8F 48 01 00 00 E8 ?? ?? ?? ?? 48 8B C8 0F 57 D2 0F 28 CE E8 ?? ?? ?? ?? 49 8D B7 C0 00 00 00',
        -- the effect gets what the curve of the speed says
        '4D 8D B7 B0 00 00 00 49 8B CE E8 ?? ?? ?? ?? 48 8B CE 48 8B D8 48 8B 38 E8 ?? ?? ?? ?? 48 8B C8 0F 57 D2 0F ' ..
        '28 CE E8 ?? ?? ?? ?? 49 8B 97 D0 01 00 00 0F 28 D0 48 8B CB FF 97 90 08 00 00',
        write = function(ctx, at, reach, speed)
            emit(ctx, at,
                '45 33 E4 41 BD 01 00 00 00',                   -- xor r12d, r12d / mov r13d, 1, as the code after it wants
                '49 8D 8F 48 01 00 00 E8', target(ctx, reach + 8),
                '48 8B C8 0F 57 D2 0F 28 CE E8', target(ctx, reach + 0x16),
                'F3 0F 11 44 24 30',                            -- movss [rsp+30h], xmm0: the reach
                '49 8D 8F B0 00 00 00 E8', target(ctx, speed + 0xB),
                '48 8B C8 F3 0F 10 54 24 30',                   -- mov rcx, rax: the effect / movss xmm2, [rsp+30h]
                '49 8B 97 D8 01 00 00 48 8B 00 FF 90 90 08 00 00',      -- mov rdx, [r15+1D8h]: what it calls the reach
                'E9', reach + 0x1A)
        end,
    },
    {
        what = 'search light',
        -- AConvertedRobot::OnRep_TeamState: it is a friend now
        'C7 44 24 70 01 01 01 FF C6 80 D0 00 00 00 FB',
        write = function(ctx, at) emit(ctx, at + 4, 'FF FF FF') end,
    },
    {
        what = 'shots flying past',
        -- AProjectileBase::Tick: the host's part and a guest's
        '80 BB F0 00 00 00 03 0F 28 CE 48 8B 03 48 8B CB 75 08 FF 90 70 06 00 00 EB 06 FF 90 68 06 00 00 80 BB EC 02 00 00 00',
        -- AProjectile::TickOnClient calls AProjectileBase's
        '48 89 5C 24 08 55 48 8B EC 48 83 EC 60 48 8B D9 E8 ?? ?? ?? ?? 80 BB F0 00 00 00 02',
        only_a_line(0x1B, '84 D2 74'),                                  -- ADroneControllerBase::OnPlayerShout
        write = function(ctx, tick, guest, room)
            ctx[room] = 0xC3
            emit(ctx, room + 4,
                '48 83 EC 58 48 89 4C 24 50 F3 0F 11 4C 24 48',         -- the shot, the seconds
                'FF 90 70 06 00 00',                                    -- as before
                '48 8B 4C 24 50 F3 0F 10 4C 24 48 48 83 C4 58 E9', target(ctx, guest + 0x11))
            emit(ctx, tick + 0x12, 'E8', room + 4, '90')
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

return rules('boss_looks_and_sounds_fix', FIXES)
