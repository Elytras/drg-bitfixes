-- bitfix/plagueheart_crash_fix.lua
--
-- Fixes an access violation while the Walking Plagueheart (and anything else with the same sound of its steps) goes about.
-- CL-172636: FSD-Win64-Shipping.exe+0x161BEB9 reading 0xB0, or +0x161BF1B or a few lines on reading 0, called by
-- UStingerIdleAudioComponent::TickComponent.
--
-- Each frame that component starts or stops the sound of the steps. It needs two things, his health and the sound, and
-- either can be gone before the other. The game stopped only when both were gone, and asked the missing one otherwise.
-- Now it stops for good when either is gone:
--
--   BE8E  if (health is there) go on; if (sound is there) go on; stop
--      -> if (health is gone) stop; if (sound is there) go on; stop
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "plagueheart_crash_fix: steps: patched at ...".
--
local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'steps',
        -- UStingerIdleAudioComponent::TickComponent: is there his health, is there the sound
        '48 8D 8B B8 00 00 00 E8 ?? ?? ?? ?? 84 C0 75 14 48 8D 8B B0 00 00 00 E8 ?? ?? ?? ?? 84 C0 0F 84 2D 01 00 00 ' ..
        '48 8D 8B B8 00 00 00 E8',
        write = function(ctx, at) emit(ctx, at + 0xE, '74 0E') end,         -- jz to the jz behind the second question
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

return rules('plagueheart_crash_fix', FIXES)
