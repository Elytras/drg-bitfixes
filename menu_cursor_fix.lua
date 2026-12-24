-- bitfix/menu_cursor_fix.lua
--
-- Closing a menu can leave the mouse cursor on the screen and the dwarf without keys, until another menu is opened
-- and closed. It happens when every window that is left was already destroyed by whoever made it. None of the
-- game's own menus is known to do that; a mod's can.
--
-- UWindowManager::CloseTopWindow takes windows off its stack until it finds one that still lives, closes that, and,
-- when the stack is empty then, gives the input back to the game. When it finds none alive it returned before that
-- last step. Now it goes there:
--
--   A10C  cmp ecx, edi / jg (next window)
--   A110  mov rdi, [rsp+30h]   ->   jmp A1AC       gives the input back, restores rdi, returns
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "menu_cursor_fix: last window: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'last window',
        -- UWindowManager::CloseTopWindow, from the test of the window it took to its end
        '48 85 FF 75 0F 3B CF 7F B1 48 8B 7C 24 30 48 83 C4 20 5B C3 48 8B 07 B2 01 48 8B CF FF 90 80 02 ' ..
        '00 00 48 8B 07 48 8B CF FF 90 88 04 00 00 83 BB E0 00 00 00 00 7E 6E 48 63 83 E0 00 00 00 48 8B ' ..
        '8B D8 00 00 00 48 8B 4C C1 F8 E8 ?? ?? ?? ?? 48 8B BB A0 00 00 00 48 85 FF 74 23 E8 ?? ?? ?? ?? ' ..
        '48 8B 57 10 4C 8D 40 30 48 63 40 38 3B 42 38 7F 0D 48 8B C8 48 8B 42 30 4C 39 04 C8 74 02 33 FF ' ..
        '48 63 83 E0 00 00 00 48 8B D7 48 8B 8B D8 00 00 00 48 8B 4C C1 F8 48 8B 7C 24 30 48 83 C4 20 5B ' ..
        'E9 ?? ?? ?? ?? 48 8B CB E8 ?? ?? ?? ?? 48 8B 7C 24 30',
        write = function(ctx, at)
            emit(ctx, at + 9, 'E9 97 00 00 00')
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

return rules('menu_cursor_fix', FIXES)
