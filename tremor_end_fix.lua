-- bitfix/tremor_end_fix.lua       for whoever hosts the game, or plays alone
--
-- The Oppressor's tremor (the shaking ground around it that hurts and pushes) starts its particles once more when it
-- ends, and counts as active for good.
--
-- UTremorAttackComponent::EndAttack writes true into IsAttackActive, as PerformAttack does at the start. It is the
-- only place that ends an attack, so nothing ever wrote false:
--
--   A7F3  mov byte [rbx+140h], 1   ->   mov byte [rbx+140h], 0
--
-- The value goes to the other players as it always has, and they need no patch for it. They see more of the tremors
-- with this: a value that stays true was sent only once, for an Oppressor's first tremor.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "tremor_end_fix: end of a tremor: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'end of a tremor',
        -- UTremorAttackComponent::EndAttack: on the host's machine, write the value and tell about it
        '48 8B 83 A0 00 00 00 80 B8 F0 00 00 00 03 75 25 48 8B CB C6 83 40 01 00 00 01',
        write = function(ctx, at) ctx[at + 0x19] = 0 end,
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

return rules('tremor_end_fix', FIXES)
