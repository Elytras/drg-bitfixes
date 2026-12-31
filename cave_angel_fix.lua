-- bitfix/cave_angel_fix.lua
--
-- Who let go of a Cave Angel before he hung from it had a body without physics from then on, and lay down stiff when he was
-- downed. The game remembers his body's own physics when he comes to hang, but put them back whenever he let go,
-- remembered or not. This mends how you see every dwarf in your game:
--
--   781D  body.physics = remembered   ->   if (remembered) body.physics = remembered
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "cave_angel_fix: ...: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'Cave Angel',
        -- UEnemyControlStateComponent::StateExit: the body gets its physics back
        '48 8B 87 C0 00 00 00 45 33 C0 48 8B 97 88 02 00 00 48 8B 88 80 02 00 00 48 8B 01 FF 90 C8 08 00 00 ' ..
        '48 8B 8F C0 00 00 00 33 D2 48 8B 89 80 02 00 00 E8 ?? ?? ?? ??',
        write = function(ctx, at)
            emit(ctx, at, '48 8B 87 C0 00 00 00 48 8B 98 80 02 00 00',      -- mov rax, [rdi+0C0h] / mov rbx, [rax+280h]
                '48 8B 97 88 02 00 00 48 85 D2 74 0F',              -- mov rdx, [rdi+288h] / test rdx, rdx / jz
                '45 33 C0 48 8B CB 48 8B 01 FF 90 C8 08 00 00',     -- as before
                '48 8B CB 33 D2 0F 1F 00')                          -- mov rcx, rbx / xor edx, edx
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

return rules('cave_angel_fix', FIXES)
