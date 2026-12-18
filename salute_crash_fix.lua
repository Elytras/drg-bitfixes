-- bitfix/salute_crash_fix.lua
--
-- Fixes an access violation reading 0x178 when a player salutes (CL-172636: FSD-Win64-Shipping.exe+0x1559575). The
-- salute takes its montages from the equipped item's animation set (AItem::GetCharacterAnimationSet, then the set's
-- FP_Salute at 0x178 and TP_Salute at 0x180) without checking that the item has one. Every vanilla item does; a
-- modded weapon or tool whose CharacterAnimationSet was left empty crashes the game at each salute.
--
-- The fix checks the set: with none, the character's own salute montages are kept, as with no item. The first of the
-- two set reads is rewritten in its own 36 bytes. It reads FP_Salute from the set it already has instead of asking
-- the item again (a plain getter), which frees the room for the check.
--
--   before (36 bytes)                              after (36 bytes)
--                                                  test rax, rax                ; the set
--                                                  jz   done                    ; none: keep the defaults
--   cmp  qword [rax+178h], 0                       cmp  qword [rax+178h], 0
--   jz   next                                      jz   next
--   mov  rdx, [rdi]
--   mov  rcx, rdi
--   call [rdx+718h]       ; the set, again
--   mov  rcx, [rax+178h]                           mov  rcx, [rax+178h]
--   mov  [rbx+0DE0h], rcx ; CurrentSaluteMontage   mov  [rbx+0DE0h], rcx
--                                                  nop x7
-- next:                                            next:
--
-- The offsets are read from the matched code, and `done` is the target of the function's own "no item" jump. No
-- stack, unwind or gameplay changes.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt should show one "salute_crash_fix: patched at ..." line.

local PATTERN =
    '48 8B F8 48 85 C0 74 ?? ' ..                          -- mov rdi, rax (the item) / test / jz done
    '48 8B 10 48 8B C8 FF 92 ?? ?? ?? ?? ' ..              -- the item's animation set
    '48 83 B8 ?? ?? ?? ?? 00 74 1A ' ..                    -- site: cmp [rax+FP_Salute], 0 / jz next
    '48 8B 17 48 8B CF FF 92 ?? ?? ?? ?? ' ..
    '48 8B 88 ?? ?? ?? ?? 48 89 8B ?? ?? ?? ?? ' ..
    '48 8B 07 48 8B CF FF 90'                              -- next: the same for TP_Salute

local SITE, LEN = 0x14, 36

return {
    salute_null_animation_set = {
        pattern = PATTERN,
        match = function(ctx)
            local base = ctx:address()
            local site = base + SITE
            local done = base + 8 + ctx[base + 7]          -- the "no item" jump's target
            local fp = { ctx[site + 3], ctx[site + 4], ctx[site + 5], ctx[site + 6] }       -- FP_Salute's offset
            local cur = { ctx[site + 0x20], ctx[site + 0x21], ctx[site + 0x22], ctx[site + 0x23] } -- CurrentSaluteMontage's

            local code = {}
            local function emit(...)
                for _, b in ipairs({ ... }) do code[#code + 1] = b end
            end
            emit(0x48, 0x85, 0xC0)                                  -- test rax, rax
            emit(0x74, (done - (site + 5)) & 0xFF)                  -- jz   done
            emit(0x48, 0x83, 0xB8, fp[1], fp[2], fp[3], fp[4], 0x00) -- cmp  qword [rax+FP], 0
            emit(0x74, (site + LEN - (site + #code + 2)) & 0xFF)    -- jz   next
            emit(0x48, 0x8B, 0x88, fp[1], fp[2], fp[3], fp[4])      -- mov  rcx, [rax+FP]
            emit(0x48, 0x89, 0x8B, cur[1], cur[2], cur[3], cur[4])  -- mov  [rbx+Current], rcx
            while #code < LEN do emit(0x90) end

            if done - (site + 5) > 0x7F then
                print(('salute_crash_fix: done at %X out of reach, NOTHING written'):format(done))
                return
            end
            for i = 1, LEN do ctx[site + i - 1] = code[i] end
            print(('salute_crash_fix: patched at %X'):format(site))
        end
    }
}
