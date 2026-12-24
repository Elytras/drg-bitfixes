-- bitfix/loadout_shuffle_fix.lua
--
-- Shuffling a loadout other than the selected one mixes the two: the weapons of the shuffled one change, but the new
-- upgrades, overclocks and skins go to the selected one, over what you had chosen there.
--
-- ULoadoutFunctionLibrary::RandomizeWeaponLoadout is told which loadout to shuffle, and finds that one's row for the
-- weapons. The function that does the work gets this row, but not the number, and asks for the upgrades and skins of
-- the selected loadout.
--
-- The first function is rewritten in its own place (112 bytes, with the padding after it). It now selects the loadout
-- to shuffle while the work is done, and then again the one that was selected:
--
--   save = GetFSDSaveGame(context)
--   again:
--     swap(GetCharacterSave(save, class)->SelectedLoadout, number)
--     if (done) return
--     work(context, save, the selected row, class)
--     done = true, again
--
-- Nothing is saved or told to anybody in between. A loadout that was never touched is made first, as when it is
-- selected; before, its shuffle went to the selected one altogether. The shuffled loadout of a random beer comes
-- another way and stays as it was.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "loadout_shuffle_fix: shuffled loadout: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'shuffled loadout',
        -- ULoadoutFunctionLibrary::RandomizeWeaponLoadout and the padding after it
        '48 89 5C 24 08 48 89 74 24 10 48 89 7C 24 18 41 56 48 83 EC 20 48 8B 01 41 8B F8 48 8B F2 4C 8B ' ..
        'F1 FF 90 60 01 00 00 48 8B C8 E8 ?? ?? ?? ?? 44 8B C7 48 8B D6 48 8B 98 F8 06 00 00 48 8B CB E8 ' ..
        '?? ?? ?? ?? 4C 8B C0 4C 8B CE 48 8B D3 49 8B CE 48 8B 5C 24 30 48 8B 74 24 38 48 8B 7C 24 40 48 ' ..
        '83 C4 20 41 5E E9 ?? ?? ?? ?? CC CC CC CC CC CC',
        -- The start of the function that does the work, with its first look at a character's save
        '40 55 53 56 57 41 54 41 55 41 56 41 57 48 8D 6C 24 C8 48 81 EC 38 01 00 00 0F 29 B4 24 20 01 00 ' ..
        '00 48 8B 05 ?? ?? ?? ?? 48 33 C4 48 89 45 10 4D 8B F9 4C 89 4D 80 4C 89 45 90 48 8B FA 48 89 55 ' ..
        '88 4C 8B F1 48 89 4C 24 30 E8 ?? ?? ?? ?? 48 8B C8 49 8B D7 E8 ?? ?? ?? ?? 48 8B CF 48 89 45 A8 ' ..
        '48 8B F0 E8 ?? ?? ?? ?? 45 33 FF 84 C0 0F 84 ?? ?? ?? ?? B2 01 48 8B CF E8 ?? ?? ?? ?? E8 ?? ?? ' ..
        '?? ?? 48 8B 88 70 07 00 00 48 8B 99 10 01 00 00 48 8B CF 48 8B D3 E8 ?? ?? ?? ?? 48 8B D3 48 8B ' ..
        'CF 44 8B 80 68 01 00 00',
        -- Finds a loadout's row by its number
        '48 89 5C 24 08 57 48 83 EC 30 49 63 D8 48 8B F9 48 85 D2 74 15 48 8B 42 30 48 8D 4A 30 FF 50 10 ' ..
        '0F 10 00 0F 11 44 24 20 EB 0C 33 C0 48 89 44 24 20 48 89 44 24 28 48 8D 44 24 20 48 8B CF 0F 10 ' ..
        '00 48 8D 54 24 20 0F 29 44 24 20 E8 ?? ?? ?? ?? 4C 8B C0 3B 98 F8 01 00 00 7D 19 48 69 C3 84 00 ' ..
        '00 00 49 03 80 F0 01 00 00 48 8B 5C 24 40 48 83 C4 30 5F C3 33 D2 49 8B C8 48 8B 5C 24 40 48 83 ' ..
        'C4 30 5F E9 ?? ?? ?? ??',
        -- UGameFunctionLibrary::GetFSDSaveGame
        '40 53 48 83 EC 20 48 8B D9 48 85 C9 74 2B E8 ?? ?? ?? ?? 48 85 C0 74 21 48 8B 03 48 8B CB FF 90 ' ..
        '60 01 00 00 48 8B C8 E8 ?? ?? ?? ?? 48 8B 80 F8 06 00 00 48 83 C4 20 5B C3 33 C0 48 83 C4 20 5B ' ..
        'C3',
        write = function(ctx, at, work, row, get_save)
            local character_save, selected_row = target(ctx, work + 0x97), target(ctx, row + 0x84)
            local again = at + 37
            local save = emit(ctx, at + 21,                                     -- the pushes before stay
                '41 8B F8 48 8B F2 4C 8B F1 ',                                  -- mov edi, r8d / rsi, rdx / r14, rcx
                'E8', get_save, '48 93')                                        -- xchg rax, rbx
            assert(save == again)
            local restore = at + 90
            local call = emit(ctx, again,
                '48 8B D6 48 8B CB E8', character_save,                         -- mov rdx, rsi / mov rcx, rbx
                '87 B8 68 01 00 00 4D 85 F6 74 1F ',                            -- xchg [rax+168h], edi / test r14 / jz
                '33 D2 48 91 E8', selected_row,                                 -- xor edx, edx / xchg rax, rcx
                '4C 8B C0 4C 8B CE 48 8B D3 49 8B CE E8', work,                 -- mov r8, rax / r9, rsi / rdx, rbx / ...
                '45 33 F6 EB CB')                                               -- xor r14d, r14d / jmp again
            assert(call == restore)
            emit(ctx, restore,
                '48 8B 5C 24 30 48 8B 74 24 38 48 8B 7C 24 40 48 83 C4 20 41 5E C3')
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

return rules('loadout_shuffle_fix', FIXES)
