-- bitfix/rejoin_ammo_fix.lua       CHANGES THE BALANCE
--
-- In a mission with less or more ammunition than usual, whoever left and came back could carry what is usual elsewhere.
-- Whoever is back keeps what they had, but the game left out the mission's part along with the filling. The game counts
-- your ammunition on your own machine, so whoever comes back needs this file, not the host:
--
--   DC29  if (not back) { most = most * mission; clip = its size; carried = most }
--   ->    most = most * mission; if (not back) { clip = its size; carried = most }
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "rejoin_ammo_fix: less or more ammunition: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'less or more ammunition',
        -- AAmmoDrivenWeapon gets its upgrades: back? / most * mission / the clip and what is carried
        '80 BF 94 03 00 00 00 0F 85 F6 00 00 00 48 89 5C 24 48 0F 29 74 24 20 F3 0F 10 35 ?? ?? ?? ?? E8 ' ..
        '?? ?? ?? ?? 48 8B D8 48 8D 8F 18 FC FF FF 48 8B 87 18 FC FF FF FF 90 60 01 00 00 48 8B C8 E8 ?? ' ..
        '?? ?? ?? 48 8B C8 48 8B D3 E8 ?? ?? ?? ?? 48 8B 5C 24 48 48 8B 10 48 63 40 08 4C 8D 14 C2 49 3B ' ..
        'D2 0F 84 7B 00 00 00 48 8B 87 F0 FE FF FF 44 0F B6 80 88 00 00 00 90 4C 8B 0A 49 8B 41 30 49 63 ' ..
        '49 38 48 03 C8 48 3B C1 74 15 44 38 00 74 0A 48 FF C0 48 3B C1 75 F3 EB 06 F3 41 0F 59 71 40 48 ' ..
        '83 C2 08 49 3B D2 75 CF 0F 2E 35 ?? ?? ?? ?? 7A 02 74 2F 66 0F 6E 8F 98 02 00 00 F3 0F 10 05 ?? ' ..
        '?? ?? ?? 0F 5B C9 F3 0F 59 CE F3 0F 58 C9 F3 0F 5C C1 F3 0F 2D C0 D1 F8 F7 D8 89 87 98 02 00 00 ' ..
        'EB 06 8B 87 98 02 00 00 8B 8F 9C 02 00 00 8B D0 0F 28 74 24 20 89 8F B8 02 00 00 89 87 B4 02 00 ' ..
        '00 EB 0C 8B 8F B8 02 00 00 8B 97 98 02 00 00 8D 04 0A 48 8B 8F 80 00 00 00 48 81 C1 28 01 00 00',
        write = function(ctx, at)
            emit(ctx, at + 7, '66 0F 1F 44 00 00')                  -- back: go on all the same
            ctx[at + 0x63] = 0x79                                   -- the two jumps to where nothing is multiplied
            ctx[at + 0xB2] = 0x2D
            emit(ctx, at + 0xE0,
                '8B 97 98 02 00 00 0F 28 74 24 20',                 -- mov edx, [rdi+298h]: most / as before
                '80 BF 94 03 00 00 00 75 12',                       -- cmp byte [rdi+394h], 0: back? / jne
                '89 97 B4 02 00 00 8B 8F 9C 02 00 00 89 8F B8 02 00 00',    -- carried = most / clip = its size
                '8B 8F B8 02 00 00 0F 1F 00')                       -- mov ecx, [rdi+2B8h]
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

return rules('rejoin_ammo_fix', FIXES)
