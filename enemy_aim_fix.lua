-- bitfix/enemy_aim_fix.lua       for whoever hosts the game, or plays alone. CHANGES THE BALANCE
--
-- The Glyphid Menace and the Korlok Tyrant-Weed's sprouts always shot exactly where they aimed, though their attacks ask
-- for a scatter of up to 4 and 3 degrees. The game never read that number. With this file it does, so some of their
-- shots miss, the more the farther away they are. No other enemy asks for a scatter; those shoot as before.
--
-- To make room, the part that brings the way of the shot to a length of 1 goes, as the engine's function for a random
-- way within a cone does that, too:
--
--   B0F5  way = normal(target - muzzle)   ->   way = random way in a cone(target - muzzle, RandomAngle)
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "enemy_aim_fix: scatter: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'scatter',
        -- UNormalProjectileAttack::Fire: the way from the muzzle [r8] to the target [r9], and its length made 1
        'F3 45 0F 10 21 41 0F 28 CA F3 45 0F 5C 20 F3 41 0F 59 CA 41 0F 28 D3 F3 41 0F 59 D3 41 0F 28 C4 ' ..
        'F3 41 0F 59 C4 F3 0F 58 D0 F3 0F 58 D1 0F 2F 15 ?? ?? ?? ?? 76 71 F3 0F 10 25 ?? ?? ?? ?? 0F 28 ' ..
        'EA 0F 28 DA 0F 28 D4 F3 0F 52 EB F3 0F 59 DC 0F 28 C5 F3 0F 59 C5 0F 28 CB F3 0F 59 C8 0F 28 C5 ' ..
        'F3 0F 5C D1 F3 0F 59 C2 F3 0F 58 E8 0F 28 CD 0F 28 C5 F3 0F 59 CD F3 0F 59 D9 F3 0F 5C E3 F3 0F ' ..
        '59 C4 F3 0F 58 E8 0F 28 C5 0F 28 CD F3 41 0F 59 C2 F3 41 0F 59 CB F3 41 0F 59 EC 44 0F 28 D0 44 ' ..
        '0F 28 D9 44 0F 28 E5 F3 0F 10 71 40',
        -- UKismetMathLibrary::execRandomUnitVectorInConeInDegrees: times pi / 180, and the call of FMath::VRandCone
        '48 85 C0 F3 0F 59 15 ?? ?? ?? ?? 0F 95 C1 48 03 C8 F2 0F 11 44 24 30 8B 44 24 28 48 89 4B 20 48 ' ..
        '8D 4C 24 40 89 44 24 38 E8 ?? ?? ?? ??',
        write = function(ctx, at, cone)
            emit(ctx, at + 5,
                'F3 45 0F 5C 20',                           -- subss xmm12, [r8], as before
                'F3 0F 10 51 58',                           -- movss xmm2, [rcx+58h]: RandomAngle, right after the class
                'F3 0F 59 15', target(ctx, cone + 7),       -- in radians
                'F3 44 0F 11 64 24 30 F3 44 0F 11 5C 24 34 F3 44 0F 11 54 24 38',   -- the way to [rsp+30h]
                '48 8D 54 24 30 48 8D 4C 24 50 E8', target(ctx, cone + 0x29),
                'F3 44 0F 10 64 24 50 F3 44 0F 10 5C 24 54 F3 44 0F 10 54 24 58',   -- the new one from [rsp+50h]
                '48 8B CB E9', at + 0xA7)                   -- mov rcx, rbx / to where its length would be 1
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

return rules('enemy_aim_fix', FIXES)
