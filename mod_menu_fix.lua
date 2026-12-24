-- bitfix/mod_menu_fix.lua
--
-- Two slips of the game's own mod menu. Only your own lists change, and each of the two works without the other.
--
-- sorting: mods (or authors) that start with a small letter came after all the others, behind Z: the two texts were
-- compared letter by letter as they are, and a small letter has a higher number than any capital. Now A to Z count as
-- small letters while two texts are compared, the way the game compares texts elsewhere:
--
--   3163  two loops that compare the names (+28h), then the authors (+D0h)   ->   one loop that is run for both, and
--                                                                                 turns A to Z into small letters
--
-- loadouts: a mod loadout went on counting a mod you have no longer, when two such mods stood next to one another. The
-- game walks along the list and takes out what is gone; the rest moves up, so the next one was passed over. Now each of
-- the four lists is walked from its end:
--
--   631F  if (at == end) done               ->   swap(at, end), and start with the step
--   63DF  at += 16; if (at != end) go on    ->   at -= 16; if (at >= end) go on           (and so three times more)
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "mod_menu_fix: ...: patched at ..." for each of the two.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'sorting',
        -- UUGCRegistry::GetPackagesSorted: which of two mods comes first, up to where both texts are compared
        '83 7A 30 00 48 8D 05 ?? ?? ?? ?? 49 8B D8 48 8B FA 48 8B F1 74 06 4C 8B 4A 28 EB 03 4C 8B C8 41 ' ..
        '83 78 30 00 74 06 49 8B 50 28 EB 03 48 8B D0 4C 2B CA 44 0F B7 02 33 C9 66 46 3B 04 0A 75 0F 48 ' ..
        '83 C2 02 66 45 85 C0 75 E9 44 8B D1 EB 07 45 1B D2 41 83 CA 01 39 8F D8 00 00 00 74 09 4C 8B 87 ' ..
        'D0 00 00 00 EB 03 4C 8B C0 39 8B D8 00 00 00 74 07 48 8B 83 D0 00 00 00 4C 2B C0 66 0F 1F 44 00 ' ..
        '00 0F B7 10 66 42 3B 14 00 75 0E 48 83 C0 02 66 85 D2 75 ED 44 8B C9 EB 07 45 1B C9 41 83 C9 01 ' ..
        '0F B6 87 04 01 00 00 BA FF FF FF FF',
        write = function(ctx, at)
            emit(ctx, at + 0x14,
                '41 BB 28 00 00 00',                    -- mov r11d, 28h
                -- Both texts, A (rdi) and B (rbx). A length of zero serves as the empty text:
                '4E 8D 44 1F 08 41 83 38 00',           -- text: lea r8, [rdi+r11+8] / cmp dword [r8], 0
                '4D 0F 45 40 F8',                       -- cmovnz r8, [r8-8]
                '4A 8D 4C 1B 08 83 39 00',              -- lea rcx, [rbx+r11+8] / cmp dword [rcx], 0
                '48 0F 45 49 F8 4C 2B C1',              -- cmovnz rcx, [rcx-8] / sub r8, rcx
                -- A letter of each, A to Z made small:
                '0F B7 11 46 0F B7 0C 01',              -- letter: movzx edx, word [rcx] / movzx r9d, word [rcx+r8]
                '48 83 C1 02',                          -- add rcx, 2
                '8D 42 BF 83 F8 1A 73 03 83 C2 20',     -- if (edx - 41h < 1Ah) edx += 20h
                '41 8D 41 BF 83 F8 1A 73 04 41 83 C1 20',
                '41 3B D1 75 06',                       -- cmp edx, r9d / jne other
                '85 D2 75 D3 EB 07',                    -- test edx, edx / jne letter / jmp done
                '45 1B C9 41 83 C9 01',                 -- other: r9d = B is less ? -1 : 1
                -- The first time that was the name (r10d), the second time it is the author (r9d):
                '41 80 FB 28 75 08',                    -- done: cmp r11b, 28h / jne out
                '45 8B D1 41 B3 D0 EB 9E',              -- mov r10d, r9d / mov r11b, 0D0h / jmp text
                '33 C9 EB 20')                          -- out: xor ecx, ecx / jmp to where both are used
        end,
    },
    {
        what = 'loadouts',
        -- UUGCSettings::CleanupSlots: up to the first loadout's loop, between the loops, and after the last one
        '49 8B 7E 38 4C 89 6C 24 48 4D 8D 6E 38 4C 89 7C 24 40 4D 63 7D 08 49 C1 E7 04 4C 03 FF 49 3B FF ' ..
        '0F 84 ?? ?? ?? ?? 0F 1F 84 00 00 00 00 00',
        '48 83 C7 10 49 3B FF 0F 85 ?? ?? ?? ?? 4C 8B 75 30 49 8B 7E 50 4D 8D 6E 50 4D 63 7D 08 49 C1 E7 ' ..
        '04 4C 03 FF 49 3B FF 0F 84 ?? ?? ?? ?? 0F 1F 40 00',
        '48 83 C7 10 49 3B FF 0F 85 ?? ?? ?? ?? 4C 8B 75 30 49 8B 7E 68 4D 8D 6E 68 4D 63 7D 08 49 C1 E7 ' ..
        '04 4C 03 FF 49 3B FF 0F 84 ?? ?? ?? ?? 0F 1F 40 00',
        '48 83 C7 10 49 3B FF 0F 85 ?? ?? ?? ?? 4C 8B 75 30 4D 8D AE 80 00 00 00 49 8B 7D 00 4D 63 7D 08 ' ..
        '49 C1 E7 04 4C 03 FF 49 3B FF 0F 84 ?? ?? ?? ?? 90',
        '48 83 C7 10 49 3B FF 0F 85 ?? ?? ?? ?? 4C 8B 6C 24 48 4C 8B 7C 24 40 48 8B B4 24 90 00 00 00 48 ' ..
        '83 C4 50 41 5E 41 5C 5F 5B 5D C3',
        write = function(ctx, start, second, third, fourth, last)
            local function loop(head, tail)
                emit(ctx, head, '49 87 FF E9', tail, '90')          -- xchg r15, rdi / jmp tail
                ctx[tail + 2], ctx[tail + 8] = 0xEF, 0x8D           -- sub rdi, 10h / cmp rdi, r15 / jge
            end
            loop(start + 0x1D, second)
            loop(second + 0x24, third)
            loop(third + 0x24, fourth)
            loop(fourth + 0x27, last)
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

return rules('mod_menu_fix', FIXES)
