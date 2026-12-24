-- bitfix/voice_volume_fix.lua
--
-- With others in voice chat: while you move the voice slider in the options you hear them at a twelfth of the volume
-- that the same place of the slider gives once the options are closed. So whoever goes by ear turns them up too far.
--
-- The game turns voices up twelvefold. UFSDGameUserSettings::UpdateVolumeSettings and ApplySettings, which closing the
-- options calls, do so when they hand the volume to the voices' sound class. SetVolume, which the slider calls, hands
-- it over plain.
--
-- Voice is the last of SetVolume's cases, right before the part that all of them share, so the missing
-- multiplication goes between them. The shared part tested and divided twice; done once, it leaves the room:
--
--   56A4  case voice:   mov r8, [rcx+378h] / movss [rcx+310h], xmm2      as it was
--   56B3  mulss xmm2, [12.0]                                             new
--   56BB  divss xmm2, 100 / if (r8) r8->Volume = xmm2                    the other cases jump here (8 further)
--   56CA  if (r8 == effects) the menus' class gets it too / ret
--
-- The factor is not written here: it is read from the instruction with which UpdateVolumeSettings multiplies.
-- What the slider saves, and what the other sliders do, stays as it was.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "voice_volume_fix: voice slider: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'voice slider',
        -- UFSDGameUserSettings::SetVolume, from the test of the kind of volume to its end
        '83 F8 05 0F 87 8A 00 00 00 4C 8D 0D ?? ?? ?? ?? 41 8B 94 81 ?? ?? ?? ?? 49 03 D1 FF E2 4C 8B 81 ' ..
        '48 03 00 00 F3 0F 11 91 A0 02 00 00 EB 53 4C 8B 81 50 03 00 00 F3 0F 11 91 A4 02 00 00 EB 42 4C ' ..
        '8B 81 58 03 00 00 F3 0F 11 91 A8 02 00 00 EB 31 4C 8B 81 70 03 00 00 F3 0F 11 91 B0 02 00 00 EB ' ..
        '20 4C 8B 81 60 03 00 00 F3 0F 11 91 AC 02 00 00 EB 0F 4C 8B 81 78 03 00 00 F3 0F 11 91 10 03 00 ' ..
        '00 4D 85 C0 74 0D 0F 28 C2 F3 0F 5E C1 F3 41 0F 11 40 28 4C 3B 81 60 03 00 00 75 10 48 8B 81 68 ' ..
        '03 00 00 F3 0F 5E D1 F3 0F 11 50 28 C3 90',
        -- UFSDGameUserSettings::UpdateVolumeSettings, its last part: the voices
        '48 8B 81 78 03 00 00 48 85 C0 74 19 F3 0F 10 81 10 03 00 00 F3 0F 5E C1 F3 0F 59 05 ?? ?? ?? ?? ' ..
        'F3 0F 11 40 28 C3',
        write = function(ctx, set, update)
            local factor = target(ctx, update + 0x1C)
            emit(ctx, set + 5, 'A4')                                            -- ja: an unknown kind goes to the ret
            for _, jump in ipairs { 0x2C, 0x3D, 0x4E, 0x5F, 0x70 } do           -- the other five cases skip the mulss
                ctx[set + jump + 1] = ctx[set + jump + 1] + 8
            end
            local shared = emit(ctx, set + 0x81, 'F3 0F 59 15', factor)         -- mulss xmm2, [factor]
            emit(ctx, shared,
                'F3 0F 5E D1 4D 85 C0 74 06 F3 41 0F 11 50 28 ',                -- divss / test r8 / jz / movss [r8+28h]
                '4C 3B 81 60 03 00 00 75 0C ',                                  -- cmp r8, [rcx+360h] / jnz ret
                '48 8B 81 68 03 00 00 F3 0F 11 50 28 C3')                       -- mov rax, [rcx+368h] / movss [rax+28h]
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

return rules('voice_volume_fix', FIXES)
