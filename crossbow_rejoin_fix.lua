-- bitfix/crossbow_rejoin_fix.lua       CHANGES THE BALANCE
--
-- Whoever left a mission and came back had one bolt less for the crossbow: 12 and one on the string came back as 11 and
-- one. With the overclock that shoots three at a time it was the other way round: every plain bolt was back, as if new.
-- What is carried is kept, but not what is on the string; the game then empties the string and fills it from what was
-- kept. And with three at a time it fills up what is carried without asking whether somebody is back, as it does ask
-- for any other gun. The game counts your ammunition on your own machine, so whoever comes back needs this file when
-- they come back, not the host:
--
--   F5D9  if (three at a time) carried = most   ->   if (three at a time and not back) carried = most
--   F63D  fill the string from what is carried  ->   if (back and carried <= most) carried += what fits on the string;
--                                                    fill the string from what is carried
--
-- Whoever left with an empty string finds it filled for nothing, but never has more than the crossbow holds.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "crossbow_rejoin_fix: bolts of who is back: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'bolts of who is back',
        -- ACrossbow gets its upgrades, the end of it: three at a time? / most / an empty string / the other kind in hand? /
        -- fill the string
        '80 BB F0 03 00 00 00 8B 8B 98 02 00 00 74 30 F3 0F 10 05 ?? ?? ?? ?? 66 0F 6E C9 0F 5B C9 F3 0F ' ..
        '5E 0D ?? ?? ?? ?? F3 0F 58 C9 F3 0F 5C C1 F3 0F 2D C0 D1 F8 6B C8 FA 89 8B B4 02 00 00 EB 02 FF ' ..
        'C9 89 8B 98 02 00 00 80 BB 6C 05 00 00 00 C7 83 B8 02 00 00 00 00 00 00 74 0A 33 D2 48 8B CF E8 ' ..
        '?? ?? ?? ?? 48 8B CF 48 8B 5C 24 30 48 83 C4 20 5F E9 ?? ?? ?? ??',
        write = function(ctx, at)
            local switch, fill = target(ctx, at + 0x60), target(ctx, at + 0x72)
            emit(ctx, at,
                '48 81 C3 B4 02 00 00 8B 4B E4',            -- add rbx, 2B4h: what is carried / mov ecx, [rbx-1Ch]: most
                '80 BB 3C 01 00 00 00 74 1C',               -- cmp byte [rbx+13Ch], 0: three at a time? / je
                '8D 41 05 33 D2 B9 06 00 00 00 F7 F1 6B C8 06',     -- most = (most + 5) / 6 * 6, as before
                '80 BB E0 00 00 00 00 75 06',               -- cmp byte [rbx+0E0h], 0: back? / jne
                '89 0B EB 02 FF C9',                        -- mov [rbx], ecx / jmp / dec ecx: one at a time, as before
                '89 4B E4 83 63 04 00',                     -- mov [rbx-1Ch], ecx / and dword [rbx+4], 0: an empty string
                '80 BB B8 02 00 00 00 74 0A',               -- cmp byte [rbx+2B8h], 0: the other kind in hand? / je
                '33 D2 48 8B CF E8', switch,                -- as before
                '80 BB E0 00 00 00 00 74 0C',               -- cmp byte [rbx+0E0h], 0: back? / je
                '8B 43 E8 8B 0B 3B 4B E4 7F 02 01 03',      -- mov eax, [rbx-18h]: what fits / carried <= most? add [rbx], eax
                '48 8B CF 48 8B 5C 24 30 48 83 C4 20 5F E9', fill,  -- as before
                '0F 1F 00')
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

return rules('crossbow_rejoin_fix', FIXES)
