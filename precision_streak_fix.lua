-- bitfix/precision_streak_fix.lua
--
-- Makes the perk Precision Streak's accuracy bonus work. After a weak point kill the perk raises the dwarf's
-- SpreadReduction stat (x2: half the spread), but no gun ever reads it. The spread multiplier
-- (UHitscanBaseComponent, used by hitscan and projectile spread alike) looks for the shooter's stats on an AFSDPawn:
--
--   Pawn = Cast<AFSDPawn>(Gun);                                        // a drone or an enemy: its own stats
--   if (!Pawn) Pawn = Cast<AFSDPawn>(Gun->IWeaponFireOwner::GetPlayerCharacter());
--   return Pawn && Pawn->PawnStatsInstance ? 1 / Pawn->PawnStatsInstance->GetStatValue(SpreadReduction) : 1;
--
-- A dwarf is an APlayerCharacter, which derives from ACharacter and not from AFSDPawn, so the second cast always fails
-- and every dwarf's spread is multiplied by 1. The perk's recoil (x2) and reload (x1.5) parts already work: their
-- readers take the dwarf's PawnStatsComponent directly.
--
-- The fix replaces the second cast, a 35-byte class test, with a read of the dwarf's own PawnStatsComponent. It takes
-- it only when the gun's Owner is that dwarf, that is, for a gun the dwarf holds. A placed sentry gun also reports its
-- engineer as GetPlayerCharacter (its Instigator), but its Owner is the sentry item, so it keeps its stock spread:
-- the perk is about the dwarf's own shooting, and its recoil and reload parts do not reach sentries either.
--
--   before (35 bytes)                              after (35 bytes)
--   call AFSDPawn::StaticClass                     mov  rax, [rdi+0A0h]       ; the gun
--   ...  IsA(Character, AFSDPawn)                  cmp  [rax+0E0h], rbx       ; AActor::Owner == the dwarf?
--   jg   one                                       jne  one                   ; no: 1.0, as before
--   ...                                            mov  rax, [rbx+PawnStatsComponent]
--   jne  one                                       jmp  stats                 ; null still gives 1.0
--                                                  nop x10
-- getstats:                                        getstats:                  ; the AFSDPawn path, unchanged
--   mov rcx, rbx / call GetPawnStatsInstance
-- stats:                                           stats:
--   mov rbx, rax / test rax, rax / jz one          ...
--
-- APlayerCharacter's PawnStatsComponent offset moves between builds (0xB68 on CL-166125, 0xB70 on CL-172636), so it
-- is read from the game's own recoil code, which tests that its owner is an APlayerCharacter and then loads that
-- field. The gun's offset (UActorComponent's owner) and `one` are read from the matched code; AActor::Owner (0xE0) is
-- the engine's. Nothing is written unless both sites are found. No stack, unwind or other gameplay changes.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt should show one "precision_streak_fix: patched at ..." line.

-- the spread multiplier, from its GetOwner() read to the AFSDPawn stats read
local SPREAD =
    '48 8B 9F ?? ?? ?? ?? 48 85 DB 0F 84 ?? ?? ?? ?? ' ..      -- mov rbx, [rdi+OwnerPrivate] / jz one
    'E8 ?? ?? ?? ?? 48 8B D0 48 8B CB E8 ?? ?? ?? ?? ' ..      -- the IWeaponFireOwner interface
    '48 85 C0 74 ?? 48 8B 10 48 8B C8 FF 52 ?? ' ..            -- ->GetPlayerCharacter()
    '48 8B D8 48 85 C0 74 ?? ' ..                              -- mov rbx, rax / jz one
    'E8 ?? ?? ?? ?? 48 8B 53 10 4C 8D 40 30 48 63 40 38 ' ..   -- site: IsA(rbx, AFSDPawn)
    '3B 42 38 7F ?? 48 8B C8 48 8B 42 30 4C 39 04 C8 75 ?? ' ..
    '48 8B CB E8 ?? ?? ?? ?? 48 8B D8 48 85 C0 74'              -- getstats: ... stats: mov rbx, rax

-- the recoil multiplier: IsA(rsi, APlayerCharacter), then rsi->PawnStatsComponent
local RECOIL =
    'E8 ?? ?? ?? ?? 48 8B 56 10 4C 8D 40 30 48 63 40 38 3B 42 38 7F ?? ' ..
    '48 8B C8 48 8B 42 30 4C 39 04 C8 75 ?? 48 8B B6 ?? ?? ?? ?? 48 85 F6 74 ?? ' ..
    'E8 ?? ?? ?? ?? 48 8B CE 48 8B 90 ?? ?? ?? ?? E8'

local SITE, LEN, STATS = 0x36, 35, 0x61   -- pattern -> the class test, its size, pattern -> stats
local OWNER = 0xE0                         -- AActor::Owner (UE 4.27)

local site, one, gun, stats, psc, done

local function u32(ctx, at)
    return ctx[at] | (ctx[at + 1] << 8) | (ctx[at + 2] << 16) | (ctx[at + 3] << 24)
end

-- write once both patterns have been seen, in whichever order bitfix runs them
local function try(ctx)
    if done or not site or not psc then return end
    done = true
    local code = {}
    local function emit(...)
        for _, b in ipairs({ ... }) do code[#code + 1] = b end
    end
    local function dword(v) emit(v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF) end

    emit(0x48, 0x8B, 0x87); dword(gun)                         -- mov rax, [rdi+gun]
    emit(0x48, 0x39, 0x98); dword(OWNER)                       -- cmp [rax+Owner], rbx
    emit(0x75, (one - (site + #code + 2)) & 0xFF)              -- jne one
    emit(0x48, 0x8B, 0x83); dword(psc)                         -- mov rax, [rbx+PawnStatsComponent]
    emit(0xEB, (stats - (site + #code + 2)) & 0xFF)            -- jmp stats
    while #code < LEN do emit(0x90) end

    if one - site > 0x7F or psc < 0x800 or psc > 0x2000 or psc % 8 ~= 0 then
        print(('precision_streak_fix: unexpected layout (one %X, PawnStatsComponent %X), NOTHING written')
            :format(one, psc))
        return
    end
    for i = 1, LEN do ctx[site + i - 1] = code[i] end
    print(('precision_streak_fix: patched at %X (PawnStatsComponent at %X)'):format(site, psc))
end

return {
    precision_streak_spread = {
        pattern = SPREAD,
        match = function(ctx)
            local base = ctx:address()
            site, stats = base + SITE, base + STATS
            one = base + SITE + ctx[base + SITE - 1]           -- the "no character" jump's target
            if one >= 0x80 + base + SITE then one = one - 0x100 end
            gun = u32(ctx, base + 3)
            try(ctx)
        end
    },
    precision_streak_stats_offset = {
        pattern = RECOIL,
        match = function(ctx)
            local found = u32(ctx, ctx:address() + 0x26)
            if psc and psc ~= found then
                print(('precision_streak_fix: PawnStatsComponent read as %X and %X, NOTHING written'):format(psc, found))
                done = true
                return
            end
            psc = found
            try(ctx)
        end
    }
}
