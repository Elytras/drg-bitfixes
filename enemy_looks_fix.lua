-- bitfix/enemy_looks_fix.lua
--
-- Seven small things about enemies and critters that looked or sounded wrong. Only what your own game shows changes,
-- but for the sand shark's dive, which the host's game decides. Each of them works without the others.
--
-- weak points: a weak point whose material glows by itself went dark after its first hit, and several that lit up at
-- once took light from each other. The game takes off what it added in the frame before, but it noted the whole glow,
-- the material's own too, and had one note for all the weak points of an enemy. Now each has its own, of what it
-- added:
--
--   C825  glow = own + added - last; last = glow   ->   glow = own + added - its last; its last = added
--   CA57  switched off: active = false   ->   switched off: its last = 0; active = false
--
-- goo bomber, way: a goo bomber that died in the air was thrown back to where it had come from. The way it last went
-- is kept as the place before minus the place now, and the push went along it. Now it goes the other way, on ahead:
--
--   4845  push = way * strength   ->   push = way * -strength
--
-- goo bomber, sound: the sound of its fall broke off when it hit the ground. It was to fade out within half a second,
-- but the time and the volume were swapped:
--
--   46B1  fade out(0 seconds, to volume 0.5)   ->   fade out(0.5 seconds, to volume 0)
--
-- grabber: the grabber has a light that shows while it carries somebody. Letting go switched it on once more, so it
-- glowed for the rest of its life. The host's game and a guest's have a copy of that code each:
--
--   C649, 6FAB  light.hidden = false   ->   light.hidden = true
--
-- microwave gun: a crawler boiled to death with it bursts into pieces that are to have its own skin and shape. The
-- effect asks for "Gib_Material" and "Enemy_Mesh", but was given the skin as "Gib_MeshScale" and the shape under no
-- name, so the pieces came with the effect's defaults. The two names now stand where the game built the wrong one:
--
--   C015  name = text("Gib_MeshScale")   ->   name = "Gib_Material"
--   C124  name = ""   ->   name = "Enemy_Mesh"
--
-- sand shark: it landed after a leap without sound and sand, and stayed above ground for a while instead of diving.
-- The game counts how long it has been in the air, but added the time on the ground, which it takes away again:
--
--   B0C4  if (near the ground) air = air + seconds   ->   if (not near the ground) air = air + seconds
--
-- glider beast: it leaned into a turn to the right, but never to the left, and a turn across the angle where 180
-- becomes -180 counted as a whole one:
--
--   591B  lean = clamp(turn / seconds / most, 0, 1)   ->   lean = clamp(shortest(turn) / seconds / most, -1, 1)
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have one line "enemy_looks_fix: ...: patched at ..." for each of the
--          seven.

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'weak points',
        -- UWeakpointGlowComponent::TickComponent: what glows is added to the material's own value, which is set
        '41 80 BF 5C 01 00 00 01 75 68 41 8B 87 B0 00 00 00 4C 8D 84 24 F0 00 00 00 89 44 24 20 48 8D 54 ' ..
        '24 20 89 44 24 24 45 33 C9 41 8B 87 B4 00 00 00 89 44 24 28 C7 84 24 F0 00 00 00 00 00 00 00 C7 ' ..
        '44 24 2C FF FF FF FF C6 44 24 30 02 48 8B 01 FF 90 A8 03 00 00 F3 0F 10 84 24 F0 00 00 00 48 8B ' ..
        '4F 20 F3 0F 58 C7 0F 28 F8 F3 41 0F 5C BF 60 01 00 00 49 8B 97 B0 00 00 00 0F 28 D7 E8 ?? ?? ?? ' ..
        '?? F3 41 0F 11 BF 60 01 00 00',
        -- UWeakpointGlowComponent::SetChannelEnabled
        '84 D2 74 11 F3 0F 10 15 ?? ?? ?? ?? 48 8B 91 B0 00 00 00 EB 18 33 D2 C6 43 2C 00 48 8B CB',
        write = function(ctx, at, off)
            -- A weak point has a number of its own at +28h, which is made 0 with it and which nobody uses.
            emit(ctx, at + 0x55,
                'F3 0F 10 94 24 F0 00 00 00 F3 0F 58 D7',       -- movss xmm2, [rsp+0F0h]: own / addss xmm2, xmm7
                'F3 0F 5C 57 28 EB 0C',                         -- subss xmm2, [rdi+28h]: its last / jmp over the next
                '66 0F 1F 84 00 00 00 00 00 0F 28 D7',          -- not to be added: movaps xmm2, xmm7
                '48 8B 4F 20 49 8B 97 B0 00 00 00',             -- mov rcx, [rdi+20h] / mov rdx, [r15+0B0h]
                'E8', target(ctx, at + 0x7D),                   -- set it
                'F3 0F 11 7F 28')                               -- movss [rdi+28h], xmm7
            -- mov [rbx+28h], rdx, which is 0: the number, and the two switches behind it, both off
            emit(ctx, off + 0x17, '48 89 53 28')
        end,
    },
    {
        what = 'goo bomber, way',
        -- ABomber::StopSpinAndDie: the push, x, y and z one by one
        'F3 0F 10 97 B0 04 00 00 48 8D 54 24 50 48 8B 8F 10 03 00 00 0F 28 C2 F3 0F 59 87 54 04 00 00 0F ' ..
        '28 CA 41 B8 01 00 00 00 F3 0F 59 8F 58 04 00 00 48 8B 19 F3 0F 59 97 5C 04 00 00 F3 0F 11 44 24 ' ..
        '20 F3 0F 11 4C 24 24 F3 0F 11 54 24 28',
        write = function(ctx, at)
            emit(ctx, at,
                '0F 57 D2 F3 0F 5C 97 B0 04 00 00',             -- xorps xmm2, xmm2 / subss xmm2, [rdi+4B0h]
                '48 8D 54 24 50 48 8B 8F 10 03 00 00',          -- lea rdx, [rsp+50h] / mov rcx, [rdi+310h]
                '0F C6 D2 00 0F 10 87 54 04 00 00',             -- shufps xmm2, xmm2, 0 / movups xmm0, [rdi+454h]
                '41 B8 01 00 00 00 0F 59 C2 48 8B 19',          -- mov r8d, 1 / mulps xmm0, xmm2 / mov rbx, [rcx]
                '0F 11 44 24 20',                               -- movups [rsp+20h], xmm0
                '66 0F 1F 84 00 00 00 00 00 66 0F 1F 84 00 00 00 00 00 0F 1F 84 00 00 00 00 00')
        end,
    },
    {
        what = 'goo bomber, sound',
        -- further up in it: movss xmm2, [0.5] / xorps xmm1, xmm1
        'F3 0F 10 15 ?? ?? ?? ?? 45 33 C9 0F 57 C9 48 8B C8 48 8B 10 FF 92 48 05 00 00',
        write = function(ctx, at)
            ctx[at + 3] = 0x0D
            ctx[at + 0xD] = 0xD2
        end,
    },
    {
        what = 'grabber',
        -- AFlyingLifter::OnRep_State, and AFlyingLifter::ChangeState, where it stands once more: xor edx, edx
        '48 85 C0 74 12 45 33 C0 48 8D 15 ?? ?? ?? ?? 48 8B C8 E8 ?? ?? ?? ?? 48 8B 8B 30 04 00 00 41 B0 ' ..
        '01 33 D2 E8 ?? ?? ?? ?? C6 83 CC 04 00 00 00 EB 4E',
        '48 85 C0 74 12 45 33 C0 48 8D 15 ?? ?? ?? ?? 48 8B C8 E8 ?? ?? ?? ?? 48 8B 8B 30 04 00 00 41 B0 ' ..
        '01 33 D2 E8 ?? ?? ?? ?? C6 83 CC 04 00 00 00 EB 51',
        write = function(ctx, guest, host)
            emit(ctx, guest + 0x21, 'B2 01')                    -- mov dl, 1
            emit(ctx, host + 0x21, 'B2 01')
        end,
    },
    {
        what = 'microwave gun',
        -- UDeathComponent, boiled: the skin's name is made and given, and the empty name of the shape
        '48 8D 4C 24 70 48 89 74 24 70 48 89 74 24 78 E8 ?? ?? ?? ?? 8B 54 24 78 8D 4A 0E 89 4C 24 78 3B ' ..
        '4C 24 7C 7E 0A 48 8D 4C 24 70 E8 ?? ?? ?? ?? 48 8B 4C 24 70 4C 8D 05 ?? ?? ?? ?? 41 B9 0E 00 00 ' ..
        '00 41 BE 3F 00 00 00 41 8B D1 66 44 89 74 24 20 E8 ?? ?? ?? ?? 48 8B 8B D8 01 00 00 41 8D 56 C2 ' ..
        '48 8B 01 FF 90 68 05 00 00 48 8D 54 24 70 48 8B CF 4C 8B C0 E8 ?? ?? ?? ?? 48 8B 4C 24 70 48 85 ' ..
        'C9 74 05 E8 ?? ?? ?? ??',
        '4C 8B 83 D8 01 00 00 48 8D 54 24 70 48 8B CF 48 89 74 24 70 48 89 74 24 78 E8 ?? ?? ?? ?? 48 8B ' ..
        '4C 24 70 48 85 C9 74 05 E8 ?? ?? ?? ??',
        write = function(ctx, skin, shape)
            local names = skin + 0x1D
            emit(ctx, skin,
                '41 BE 3F 00 00 00 48 8D 05', names,            -- mov r14d, '?', for later / lea rax, [names]
                '48 89 44 24 70 C7 44 24 78 0D 00 00 00',       -- mov [rsp+70h], rax / mov dword [rsp+78h], 13
                'EB 39 90',                                     -- jmp over the names
                '47 00 69 00 62 00 5F 00 4D 00 61 00 74 00 65 00 72 00 69 00 61 00 6C 00 00 00',    -- Gib_Material
                '45 00 6E 00 65 00 6D 00 79 00 5F 00 4D 00 65 00 73 00 68 00 00 00',                -- Enemy_Mesh
                '0F 1F 84 00 00 00 00 00')
            ctx[skin + 0x81] = 0xEB                             -- the name is not from the heap: don't give it back
            emit(ctx, shape,
                '4C 8B 83 D8 01 00 00 48 8D 05', names + 26,    -- mov r8, [rbx+1D8h] / lea rax, [the second name]
                '48 89 44 24 70 C7 44 24 78 0B 00 00 00',       -- mov [rsp+70h], rax / mov dword [rsp+78h], 11
                '48 8D 54 24 70 48 8B CF E8', target(ctx, shape + 0x1A), '0F 1F 44 00 00')
        end,
    },
    {
        what = 'sand shark',
        -- ASharkEnemy::Tick: near the ground? The seconds are added if it is
        '48 8B 83 08 03 00 00 80 B8 24 04 00 00 00 74 15 F3 0F 10 05 ?? ?? ?? ?? 0F 2F 80 28 04 00 00 76 ' ..
        '04 B0 01 EB 02 32 C0 80 BB F0 00 00 00 03 0F 57 F6 0F B6 C0 88 83 5D 04 00 00 66 0F 6E C0 0F 5B ' ..
        'C0 F3 41 0F 59 C0 F3 0F 58 83 40 04 00 00 F3 0F 11 83 40 04 00 00 0F 85 4D 01 00 00',
        write = function(ctx, at)
            ctx[at + 0xF] = 0x0F                                -- jz to the seta, which gives 0 then
            emit(ctx, at + 0x1F,
                '0F 97 C0 88 83 5D 04 00 00 34 01',             -- seta al / mov [rbx+45Dh], al / xor al, 1
                '0F B6 C0 80 BB F0 00 00 00 03 0F 57 F6',       -- movzx eax, al / cmp [rbx+0F0h], 3 / xorps xmm6, xmm6
                '0F 1F 00')
        end,
    },
    {
        what = 'glider beast',
        -- UGliderBeastAnimInstance::NativeUpdateAnimation: the turn since the frame before
        'F3 41 0F 10 9E CC 00 00 00 89 45 9F 0F 28 D3 0F 57 15 ?? ?? ?? ?? 48 8D 45 97 F2 0F 11 45 97 F2 ' ..
        '0F 10 00 8B 40 08 0F 28 C8 0F C6 C9 55 F3 0F 5C 8B 7C 03 00 00 89 45 9F F2 0F 11 45 97 F3 0F 5E ' ..
        'CF 0F 2F D1 77 07 F3 0F 5D CB 0F 28 D1 48 8B 06 48 8D 55 B7 F3 0F 5E D3 48 8B CE 0F 57 C0 F3 41 ' ..
        '0F 5D D2 F3 0F 5F C2 44 0F 28 C0 FF 90 00 03 00 00',
        write = function(ctx, at)
            emit(ctx, at,
                '0F C6 C0 55 F3 0F 5C 83 7C 03 00 00',          -- shufps xmm0, xmm0, 55h / subss xmm0, [rbx+37Ch]
                'B8 00 00 B4 43 66 0F 6E D0',                   -- mov eax, 360.0 / movd xmm2, eax
                '0F 28 C8 F3 0F 5E CA F3 0F 2D C1',             -- xmm1 = turn / 360 / cvtss2si eax, xmm1
                'F3 0F 2A C8 F3 0F 59 CA F3 0F 5C C1',          -- cvtsi2ss xmm1, eax / turn = turn - xmm1 * 360
                'F3 0F 5E C7 F3 41 0F 5E 86 CC 00 00 00',       -- divss xmm0, xmm7 / divss xmm0, [r14+0CCh]
                'F3 41 0F 5D C2',                               -- minss xmm0, xmm10, which is 1
                'B8 00 00 80 BF 66 0F 6E C8 F3 0F 5F C1',       -- mov eax, -1.0 / movd xmm1, eax / maxss xmm0, xmm1
                '44 0F 28 C0 48 8B 06 48 8D 55 B7 48 8B CE',    -- movaps xmm8, xmm0 / as before: the call for its speed
                '66 0F 1F 84 00 00 00 00 00 66 0F 1F 84 00 00 00 00 00')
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

return rules('enemy_looks_fix', FIXES)
