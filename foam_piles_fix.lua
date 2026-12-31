-- bitfix/foam_piles_fix.lua
--
-- The foam of the plague cleaner: however much of it lay about, the oldest pile never went. The game wants to keep fewer
-- than 300 piles and takes the oldest away for each one more, but it counts them in a byte, which goes from 255 back to
-- 0. Now it counts in a whole number, four bytes further on, where the game has nothing:
--
--   B849, D0D55  byte count   ->   whole count
--
-- Only who hosts (or plays alone) needs it: his game takes the piles away for all.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "foam_piles_fix: count: patched at ...".
--
local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'count',
        -- AFoamPuddle::BeginPlay: one more, and are there too many; AFoamPuddle::Destroyed: one less
        'FE 43 50 0F B6 43 50 66 3B 87 78 03 00 00 0F 82 90 00 00 00',
        '48 85 C0 74 03 FE 48 50 48 8B 5C 24 30 48 83 C4 20 5F C3',
        write = function(ctx, more, less)
            emit(ctx, more, 'FF 43 54 0F B7 43 54')         -- inc dword [rbx+54h] / movzx eax, word [rbx+54h]
            emit(ctx, less + 5, 'FF 48 54')                 -- dec dword [rax+54h]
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

return rules('foam_piles_fix', FIXES)
