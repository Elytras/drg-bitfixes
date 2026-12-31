-- bitfix/pipeline_boost_fix.lua
--
-- When you host or play alone and ride a pipeline or a rail, each boost pushed you on twice as long as it pushes a guest.
-- Your game notes the push and asks the host for it, and the host is you, so it was noted twice:
--
--   F7E0  note the push   ->   if (you are not the host) note the push
--
-- So with this file you ride slower than you are used to, as fast as your guests. It is for those who host or play alone.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "pipeline_boost_fix: ...: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'boosts',
        -- UTrackMovementStateComponent, a push: the host is asked, then it is put into the queue
        '0F 28 CF 48 8B CB E8 ?? ?? ?? ?? B9 10 00 00 00 E8 ?? ?? ?? ?? 48 85 C0 74 25 F3 0F 11 78 08 F3 0F ' ..
        '11 70 0C 48 C7 00 00 00 00 00 48 8B 8B 50 02 00 00 48 89 83 50 02 00 00 0F AE F8 48 89 01 0F 28 74 ' ..
        '24 30',
        -- UCharacterStateComponent::HasAuthority
        '48 8B 81 C0 00 00 00 48 85 C0 74 0C 80 B8 F0 00 00 00 03 75 03 B0 01 C3 32 C0 C3',
        write = function(ctx, at, is_host)
            emit(ctx, at + 0xB, '48 8B CB E8', is_host, '84 C0 75 28',      -- mov rcx, rbx / test al, al / jnz to the end
                'B9 10 00 00 00 E8', target(ctx, at + 0x11), '48 85 C0 74 19',      -- as before, in fewer bytes:
                '0F 14 FE 0F 13 78 08 48 83 20 00',                 -- the push / and qword [rax], 0
                '48 8B C8 48 87 8B 50 02 00 00 48 89 01 90')        -- mov rcx, rax / xchg [rbx+250h], rcx / mov [rcx], rax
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

return rules('pipeline_boost_fix', FIXES)
