-- bitfix/ledge_grab_aim_fix.lua
--
-- Right after climbing a ledge, a shot at something close to you goes steeply up: platforms, grenades, bolts and the like
-- fly over what the crosshair is on.
--
-- Such a shot starts at the weapon's muzzle and flies to what you look at. While your arms climb, and then bring the weapon
-- up again, that muzzle hangs about half a metre below your eyes. At something 2 m away a platform then went 19 to 21 degrees
-- up at a field of view of 90, and 23 to 27 at 120. For a muzzle behind a wall the game has a way around it, which starts
-- further back. Now, while the climb or the draw animation plays, such a shot starts at your eyes and goes where you look:
--
--   1439  if (CameraToMuzzleFireCheck && a wall is before the muzzle) start.xy = eyes.xy
--      -> if (first person && (climbing || drawing the weapon)) start = eyes; else if (as before)
--
-- That goes for drawing a weapon at any other time, too. All other shots stay as they are, and so do weapons with bullets,
-- which hit from the eyes anyway. What others, turrets and enemies shoot isn't changed.
--
-- Where a shot starts and goes is worked out on the machine of who shoots, and the host takes it from there. So only who
-- shoots needs this file, as a guest as well as a host. The new code takes the room of a function of the game that does
-- nothing.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "ledge_grab_aim_fix: start: patched at ...".
--
local emit              -- at the end of the file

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
        what = 'start',
        -- UProjectileLauncherBaseComponent::Fire: whether it looks for a wall between the eyes and the muzzle
        '38 83 55 01 00 00 74 5F 48 8B 83 A8 00 00 00 48 85 C0 75 08 48 8B CB E8',
        -- whether a weapon is seen in first person, asked through what Fire knows of it, which lies at the weapon's +3E0
        '40 53 48 83 EC 20 48 8B 99 00 FF FF FF 48 85 DB 74 2A 48 8B 03 48 8B CB FF 90 C0 06 00 00 84 C0 74 09 F6 83 C4 0D',
        -- UAnimInstance::Montage_IsPlaying
        '40 53 48 83 EC 20 48 85 D2 74 5C 48 8D 99 88 00 00 00 4C 8B C2 48 8B CB 48 8D 54 24 38 E8 ?? ?? ?? ?? 48 63 44 24 38',
        only_a_line(0x26, '48 89 5C 24 08 57 48 83 EC 20 48 8B DA'),    -- ADroneControllerBase, the second laser pointer
        -- Only read, for the places of what the new code asks for: a weapon's draw animation (3A8) and the arms that play
        -- it (388), and the arms' own animation for climbing or using something (388)
        'E8 ?? ?? ?? ?? 84 C0 74 2B 48 8B 8B A8 03 00 00 48 85 C9 74 69 48 83 BB 88 03 00 00 00 74 5F E8',
        '48 89 83 88 03 00 00 48 8B 93 88 03 00 00 48 85 D2 74',
        write = function(ctx, fire, first_person, playing, room)
            local code = room + 4
            local function to(place, at) return ('%02X'):format(place - at) end
            local EYES, BEFORE = 0x4D, 0x6F
            ctx[room] = 0xC3
            local e = emit(ctx, code,
                '48 83 EC 58 48 8B 8B 00 01 00 00 48 8B 01',            -- rcx: what Fire (rbx) knows of the weapon
                '48 8D 15', first_person,
                '48 39 50 20 75', to(BEFORE, 0x1B),                     -- one in a player's hands?
                'FF D2 84 C0 74', to(BEFORE, 0x21),                     -- and in first person?
                '48 8B 83 00 01 00 00 48 8B 48 A8 48 8B 50 C8',         -- rcx: the arms, rdx: the draw animation
                '48 85 C9 74', to(BEFORE, 0x35),
                '48 83 B9 88 03 00 00 00 75', to(EYES, 0x3F),           -- climbing?
                '48 85 D2 74', to(BEFORE, 0x44),
                'E8', playing, '84 C0 74', to(BEFORE, 0x4D),            -- drawing it?
                -- EYES: start = eyes, and no look for a wall
                '48 8B 84 24 B0 00 00 00 48 89 84 24 C0 00 00 00 8B 84 24 B8 00 00 00 89 84 24 C8 00 00 00 32 C0 EB 06',
                -- BEFORE:
                '8A 83 55 01 00 00',
                '48 83 C4 58 84 C0 C3')
            assert(e == code + 0x7C)
            emit(ctx, fire, 'E8', code, '74 60 90')                     -- call it / je to where the wall is dealt with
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

return rules('ledge_grab_aim_fix', FIXES)
