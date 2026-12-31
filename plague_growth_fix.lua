-- bitfix/plague_growth_fix.lua       for whoever hosts the game, or plays alone. CHANGES THE BALANCE
--
-- In a team of three or four, the praetorian and the breeder infected by the rockpox have one or two growths more. They
-- died all the same after as many as they have for one or two players, whatever was left. With this file all growths
-- have to go, so these two last a little longer in a team of three or four. For one or two players nothing changes.
--
-- The growths were counted before the extra ones were added. Now they are counted afterwards:
--
--   AF10  left = growths; if (host) { growths = growths + extra; dress the body }
--      -> if (host) { growths = growths + extra; dress the body }; left = growths
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "plague_growth_fix: growths: patched at ...".

local emit, target      -- both at the end of the file

-- n bytes of the game's code as they are, to be written elsewhere.
local function code(ctx, at, n)
    local out = {}
    for i = 1, n do out[i] = ('%02X'):format(ctx[at + i - 1]) end
    return table.concat(out, ' ')
end

local FIXES = {
    {
        what = 'growths',
        -- UInfectionMasterComponent::BeginPlay, from the count to the end of what only the host does
        '0F B6 87 ?? ?? ?? ?? 89 87 ?? ?? ?? ?? 89 87 ?? ?? ?? ?? 48 8B 87 A0 00 00 00 80 B8 F0 00 00 00 ' ..
        '03 75 54 80 BF ?? ?? ?? ?? 00 74 32 48 8B 87 A8 00 00 00 48 85 C0 75 08 48 8B CF E8 ?? ?? ?? ?? ' ..
        '33 D2 48 8B C8 E8 ?? ?? ?? ?? 83 E8 02 B9 00 00 00 00 0F B6 C0 0F 49 C8 00 8F ?? ?? ?? ?? FF 15 ' ..
        '?? ?? ?? ?? 99 48 8B CF 2B C2 D1 F8 89 87 ?? ?? ?? ?? E8 ?? ?? ?? ??',
        -- The first 19 bytes change places with the other 100. The jumps among these stay as long as they are; the one
        -- past all of it, jne (a guest), then leads to the count, which he makes as before.
        write = function(ctx, at)
            emit(ctx, at,
                code(ctx, at + 0x13, 0x29), target(ctx, at + 0x3C),
                code(ctx, at + 0x40, 6), target(ctx, at + 0x46),
                code(ctx, at + 0x4A, 0x16), target(ctx, at + 0x60),
                code(ctx, at + 0x64, 0xF), target(ctx, at + 0x73),
                code(ctx, at, 0x13))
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

return rules('plague_growth_fix', FIXES)
