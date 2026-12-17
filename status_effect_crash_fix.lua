-- bitfix/status_effect_crash_fix.lua
--
-- Fixes memory corruption when a status effect is applied. It usually crashes somewhere else, later: one report
-- (CL-172636) died on the render thread in FMaterialRenderProxy::EvaluateUniformExpressions, reading address
-- 0xFFFFFFFFFFFFFFFF, because a material's uniform buffer pointer had been overwritten with the floats -1 and -99999.
--
-- UStatusEffectsComponent::PushActiveStatusEffectInstance looks up the effect's entry in the ActiveStatusEffects
-- array and keeps a pointer to it. It then starts the effect, which may push another effect on the same enemy or
-- player. That can add an entry, and a full array moves to a bigger block, so the pointer now leads into freed
-- memory. The function goes on to write the duration, the interval (-99999 for "apply once") and the owner list
-- through it, over whatever lives there by then.
--
-- The fix looks the entry up again once the effect has started, with the same call the function made at its top.
-- The 14 bytes for it come out of the next few lines, which remember the effect's exclusive key: the game copies the
-- key to the stack and passes that copy's address, and here the address of the key itself is passed.
--
--   before (48 bytes)                          after (48 bytes)
--                                              mov  rdx, rdi            ; the effect
--                                              mov  rcx, r14            ; the component
--                                              call FindOrAddEntry
--                                              mov  rsi, rax            ; the entry, where it is now
--   mov  rax, [rdi+50h]   ; ExclusiveKey       cmp  [rdi+50h], r12      ; r12 is 0 here
--   test rax, rax
--   jz   done                                  jz   done
--   lea  rcx, [r14+0D8h]                       lea  rcx, [r14+0D8h]
--   mov  [rsp+0D8h], rax
--   xor  r9d, r9d                              xor  r9d, r9d
--   lea  r8, [rsp+0D8h]                        lea  r8, [rdi+50h]
--   lea  rdx, [rsp+0C0h]                       lea  rdx, [rsp+0C0h]
--   call TSet::Emplace                         call TSet::Emplace
--                                              nop
-- done:                                        done:
--
-- Both call targets are read from the game's own calls, so the file holds no addresses. The first lookup is checked
-- byte for byte before anything is written; a build that changed either place is left as it is. No stack, unwind or
-- gameplay changes.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt should show one "status_effect_crash_fix: patched at ..." line.

local PATTERN =
    '49 8B 96 A0 00 00 00 4C 8D 4C 24 50 4D 8B C5 48 8B C8 E8 ?? ?? ?? ?? ' ..  -- start the effect
    '48 8B 47 50 48 85 C0 74 27 49 8D 8E D8 00 00 00 48 89 84 24 D8 00 00 00 ' ..
    '45 33 C9 4C 8D 84 24 D8 00 00 00 48 8D 94 24 C0 00 00 00 E8 ?? ?? ?? ?? ' ..
    '44 39 66 30 0F 85'                                                          -- done: cmp [rsi+30h], r12d

local SITE, EMPLACE = 0x17, 0x42   -- pattern -> the 48 bytes, pattern -> the Emplace call
local LOOKUP = -0xD6               -- pattern -> the first lookup

-- mov rdx,rdi / mov rcx,r14 / call FindOrAddEntry / movzx edx,[rdi+64h] / mov rsi,rax
local LOOKUP_BYTES = { 0x48, 0x8B, 0xD7, 0x49, 0x8B, 0xCE, 0xE8, -1, -1, -1, -1,
                       0x0F, 0xB6, 0x57, 0x64, 0x48, 0x8B, 0xF0 }

-- the function a 5-byte call at `at` goes to
local function callee(ctx, at)
    local rel = ctx[at + 1] | (ctx[at + 2] << 8) | (ctx[at + 3] << 16) | (ctx[at + 4] << 24)
    if rel >= 0x80000000 then rel = rel - 0x100000000 end
    return at + 5 + rel
end

return {
    status_effect_stale_entry = {
        pattern = PATTERN,
        match = function(ctx)
            local base = ctx:address()
            local site, lookup = base + SITE, base + LOOKUP

            for i = 1, #LOOKUP_BYTES do
                if LOOKUP_BYTES[i] >= 0 and ctx[lookup + i - 1] ~= LOOKUP_BYTES[i] then
                    print(('status_effect_crash_fix: lookup at %X unrecognised, NOTHING written'):format(lookup))
                    return
                end
            end

            local find, emplace = callee(ctx, lookup + 6), callee(ctx, base + EMPLACE)
            local code = {}
            local function emit(...)
                for _, b in ipairs({ ... }) do code[#code + 1] = b end
            end
            local function call(target)
                local rel = (target - (site + #code + 5)) & 0xFFFFFFFF
                emit(0xE8, rel & 0xFF, (rel >> 8) & 0xFF, (rel >> 16) & 0xFF, (rel >> 24) & 0xFF)
            end

            emit(0x48, 0x8B, 0xD7)                                 -- mov  rdx, rdi
            emit(0x49, 0x8B, 0xCE)                                 -- mov  rcx, r14
            call(find)
            emit(0x48, 0x8B, 0xF0)                                 -- mov  rsi, rax
            emit(0x4C, 0x39, 0x67, 0x50)                           -- cmp  [rdi+50h], r12
            emit(0x74, 0x1C)                                       -- jz   done
            emit(0x49, 0x8D, 0x8E, 0xD8, 0x00, 0x00, 0x00)         -- lea  rcx, [r14+0D8h]
            emit(0x45, 0x33, 0xC9)                                 -- xor  r9d, r9d
            emit(0x4C, 0x8D, 0x47, 0x50)                           -- lea  r8, [rdi+50h]
            emit(0x48, 0x8D, 0x94, 0x24, 0xC0, 0x00, 0x00, 0x00)   -- lea  rdx, [rsp+0C0h]
            call(emplace)
            emit(0x90)                                             -- nop

            for i = 1, #code do ctx[site + i - 1] = code[i] end
            print(('status_effect_crash_fix: patched at %X'):format(site))
        end
    }
}
