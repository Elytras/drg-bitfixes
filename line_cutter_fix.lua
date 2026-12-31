-- bitfix/line_cutter_fix.lua       for whoever hosts the game, or plays alone. CHANGES THE BALANCE
--
-- The breach cutter with the upgrade that shoots more than one line: once the lines turn upright, the outer ones are
-- beside the middle one, but went through enemies without hurting them, while enemies above and below the lines were
-- hurt. For the game the lines are one long shape, a capsule, and it always stood upright. Now it turns with the
-- lines:
--
--   4B11  sweep(from, to, no turn, capsule)   ->   sweep(from, to, the turn of the lines, capsule)
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "line_cutter_fix: outer lines: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'outer lines',
        -- ALineCutterProjectile's sweep: a capsule or a ball / which end first / the arguments of the sweep
        '4C 8D B7 70 05 00 00 48 8B 07 40 38 B7 3B 05 00 00 74 10 83 F9 01 48 8D 9F 3C 04 00 00 40 0F 95 ' ..
        'C6 EB 0E 83 F9 01 48 8D 9F 2C 04 00 00 40 0F 94 C6 48 8B CF FF 90 60 01 00 00 89 74 24 58 4C 8D ' ..
        '4C 24 70 4C 89 74 24 50 48 8D 55 80 48 8B C8 41 B0 02 48 8D 05 ?? ?? ?? ?? 48 89 44 24 48 48 8D ' ..
        '45 90 48 89 44 24 40 48 8D 05 ?? ?? ?? ?? 48 89 5C 24 38',
        -- ALineCutterProjectile::OnRep_LineRotation: the component that turns the lines
        '48 8B 89 C8 04 00 00 45 33 C0 F2 0F 11 44 24 30 89 44 24 38 C6 44 24 20 00 E8 ?? ?? ?? ??',
        write = function(ctx, at, roll)
            local root = ('%02X %02X'):format(ctx[roll + 3], ctx[roll + 4])
            emit(ctx, at + 0xA,
                '48 8D 9F 2C 04 00 00 83 F9 01 40 0F 94 C6',            -- lea rbx, [the ball] / sete sil
                '80 BF 3B 05 00 00 00 74 08 48 83 C3 10 40 80 F6 01',   -- more lines: the capsule / xor sil, 1
                '48 8B CF FF 90 60 01 00 00 89 74 24 58 4C 8D 4C 24 70',
                '4C 89 74 24 50 48 8D 55 80 48 8B C8 41 B0 02 48 8D 05', target(ctx, at + 0x55),
                '48 89 44 24 48 48 8D 45 90 48 89 44 24 40',            -- all as before
                '48 8B 87', root, '00 00 48 05 C0 01 00 00 66 90')      -- mov rax, [rdi+4C8h] / add rax, 1C0h: its turn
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

return rules('line_cutter_fix', FIXES)
