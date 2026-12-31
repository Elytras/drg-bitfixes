-- bitfix/player_heat_fix.lua       for whoever hosts the game, or plays alone. CHANGES THE BALANCE
--
-- A dwarf who was warmer than normal and stood in some heat grew hotter by 12 degrees a second, whatever the heat was: a
-- weak one that is to warm by 2 set them on fire in 4 seconds, and a strong one that is to warm by 20 took longer than
-- it should. Their resistance to heat counted for nothing, and the bar said that they were cooling down. With this file
-- each heat warms as fast as it is to: weak ones are weaker, strong ones stronger, and resistance helps.
--
-- Cold on a warm dwarf is to cool them at least as fast as they cool by themselves, which is a strength of -2. So the game
-- takes the smaller of -2 and the strength of what works on them. It did that with heat, too, whose strength is above 0:
--
--   B4BF  speed = min(strength, -2)   ->   speed = strength > 0 ? strength : min(strength, -2)
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "player_heat_fix: heat: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'heat',
        -- UPlayerTemperatureComponent::TickComponent: he is warm and something works on him; its strength is in eax and
        -- already kept as the speed
        '85 C0 74 44 0F 2F CE 88 83 ?? ?? ?? ?? F3 0F 10 44 24 20 F3 0F 11 83 ?? ?? ?? ?? 0F 86 ?? ?? ?? ' ..
        '?? B1 01 E8 ?? ?? ?? ?? 8B 8C 24 90 00 00 00 3B C8 44 0F B6 C0 0F B6 D1 44 0F 4E C2 44 88 83 ?? ' ..
        '?? ?? ?? E9 E1 00 00 00',
        write = function(ctx, at)
            local speed = {}
            for i = 1, 4 do speed[i] = ('%02X'):format(ctx[at + 8 + i]) end
            emit(ctx, at + 0x21,
                '85 C0 7F 1E B1 01 E8', target(ctx, at + 0x24),     -- test eax, eax / jg: heat / mov cl, 1 / call: -2
                '3B 84 24 90 00 00 00 7D 06',                       -- cmp eax, [rsp+90h]: the strength / jge
                '88 83', table.concat(speed), '0F 1F 84 00 00 00 00 00')    -- mov [rbx+speed], al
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

return rules('player_heat_fix', FIXES)
