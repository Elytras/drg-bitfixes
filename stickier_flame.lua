-- DRG: sticky flames stick to any actor, not just terrain
--
-- The flamethrower and the cryo cannon (AFlameThrowerItem, ACryosprayItem) trace their stream and hand the
-- hit to UStickyFlameSpawner::TrySpawnStickyFlameHit. That function first asks whether the hit actor is a
-- terrain section (Hit.Actor->IsA(ADeepCSGSection)) and spawns nothing when it is not. The fix turns
-- the start of that check into a short jump to the code after it. A hit with no actor still spawns
-- nothing, and the spawner's own rate and distance limits still apply.
--
-- This is the stickier flame example from the bitfix README (github.com/trumank/bitfix), rewritten to
-- survive builds. The function has had two shapes. Season 7 (CL-165596 to at least CL-171157) inlines
-- TrySpawnStickyFlame into it. The release before (CL-158958) had it as a small wrapper that checks
-- and then calls TrySpawnStickyFlame. There is one pattern per shape, and a build matches one of them.
-- Each pattern runs from the function entry through the end of the terrain check, so every byte read
-- or written lies inside the match. Before writing, the patch checks that the check's three
-- branches (no actor, class too shallow, wrong class) all lead to the same exit past the jump's
-- landing point. A build where neither shape matches is left as stock.
--
-- Not covered (they gate on terrain in their own code): flame wall segments
-- (AFlameWallSegment::OnComponentHit) and the Shard Diffractor's beam (AHeavyParticleCannon).
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix.txt should show one
--          "stickier_flame: terrain check skipped" line. Anything that does not check out prints why
--          and writes nothing.

-- A signed little-endian integer of `size` bytes at `at`.
local function signed(ctx, at, size)
    local v, top = 0, 128
    for i = size - 1, 0, -1 do v = v * 256 + ctx[at + i] end
    for _ = 2, size do top = top * 256 end
    if v >= top then v = v - top * 2 end
    return v
end

-- Offsets are from the pattern's start. `call` is the `call ADeepCSGSection::StaticClass` that the jump
-- overwrites, `cont` the first instruction after the check, and each jump is a conditional branch out of
-- the check, given by the end of its instruction and the size of its displacement.
local function skip(shape)
    return function(ctx)
        local at = ctx:address()
        local exit
        for _, j in ipairs(shape.jumps) do
            local target = at + j.next + signed(ctx, at + j.next - j.size, j.size)
            if exit and target ~= exit then
                print(("stickier_flame: %s at %X: the terrain check's branches disagree - NOT patching")
                      :format(shape.name, at))
                return
            end
            exit = target
        end
        if exit <= at + shape.cont then
            print(("stickier_flame: %s at %X: the terrain check's exit is not past it - NOT patching")
                  :format(shape.name, at))
            return
        end
        if ctx[at + shape.call] ~= 0xE8 then
            print(("stickier_flame: %s at %X: already patched or unrecognised - NOT patching")
                  :format(shape.name, at))
            return
        end
        -- jmp short <cont>
        ctx[at + shape.call] = 0xEB
        ctx[at + shape.call + 1] = shape.cont - (shape.call + 2)
        print(("stickier_flame: terrain check skipped in TrySpawnStickyFlameHit (%s) at %X")
              :format(shape.name, at + shape.call))
    end
end

local INLINED = {   -- Season 7: near branches, then `cmp qword [rdi+<StickyFlameClass>], 0`
    name = "inlined", call = 0x2C, cont = 0x60,
    jumps = { { next = 0x2C, size = 4 }, { next = 0x52, size = 4 }, { next = 0x60, size = 4 } },
}
local WRAPPER = {   -- CL-158958: short branches, then `movsd xmm0, [rdi+<Hit.ImpactNormal>]`
    name = "wrapper", call = 0x28, cont = 0x54,
    jumps = { { next = 0x28, size = 1 }, { next = 0x4A, size = 1 }, { next = 0x54, size = 1 } },
}

return {
    -- mov [rsp+8],rbx; mov [rsp+10h],rbp; mov [rsp+18h],rsi; push rdi; sub rsp,N; mov rdi,rcx; mov rsi,rdx
    -- lea rcx,[rdx+68h]; call FWeakObjectPtr::Get; test rax,rax; je <exit>
    -- call ADeepCSGSection::StaticClass; lea rcx,[rsi+68h]; mov rbx,rax; call FWeakObjectPtr::Get
    -- movsxd rcx,[rbx+38h]; add rbx,30h; mov rax,[rax+10h]; cmp ecx,[rax+38h]; jg <exit>
    -- mov rax,[rax+30h]; cmp [rax+rcx*8],rbx; jne <exit>; cmp qword [rdi+N],0
    { pattern = '48 89 5C 24 08 48 89 6C 24 10 48 89 74 24 18 57 48 83 EC ?? 48 8B F9 48 8B F2 48 8D 4A 68 '
             .. 'E8 ?? ?? ?? ?? 48 85 C0 0F 84 ?? ?? ?? ?? E8 ?? ?? ?? ?? 48 8D 4E 68 48 8B D8 '
             .. 'E8 ?? ?? ?? ?? 48 63 4B 38 48 83 C3 30 48 8B 40 10 3B 48 38 0F 8F ?? ?? ?? ?? '
             .. '48 8B 40 30 48 39 1C C8 0F 85 ?? ?? ?? ?? 48 83 BF ?? ?? ?? ?? 00',
      match = skip(INLINED) },
    -- the same check with this in rbp and the hit in rdi, short branches, then the call's arguments
    { pattern = '48 89 5C 24 08 48 89 6C 24 10 48 89 74 24 18 57 48 83 EC ?? 48 8B E9 48 8B FA 48 8D 4A 68 '
             .. 'E8 ?? ?? ?? ?? 48 85 C0 74 ?? E8 ?? ?? ?? ?? 48 8D 4F 68 48 8B D8 '
             .. 'E8 ?? ?? ?? ?? 48 63 4B 38 48 83 C3 30 48 8B 40 10 3B 48 38 7F ?? '
             .. '48 8B 40 30 48 39 1C C8 75 ?? F2 0F 10 47 ??',
      match = skip(WRAPPER) },
}
