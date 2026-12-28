-- bitfix/pathfinder_crash_fix.lua
--
-- Fixes an access violation, or memory corruption that crashes something else later, when the pathfinder answers an
-- enemy that no longer waits for it. CL-172636: FSD-Win64-Shipping.exe+0x19A2D3D writing to a random address, or
-- +0x19A2BF4 reading one, called by UAsyncPathRequests::TickComponent. Crash reports with names call the place
-- FFSDPhysicsReplication::RemoveReplicatedTarget.
--
-- An enemy asks the pathfinder for a point to go to and waits. For each such call the game keeps a note of 64 bytes:
-- the request, and the addresses of the Blueprint's point and success flag. The engine's latent action manager owns the
-- note, and the pathfinder has it on a list. When the enemy drops its plan the manager deletes the note, but nobody
-- takes it off that list. The answer still comes, and the game writes the point and the flag through the two addresses
-- in the deleted note, whose memory may belong to something else by then.
--
-- The fix keeps a note whose answer is still due, and turns its two addresses to the note itself. The game's own code
-- then finds it, writes the late answer where nobody reads it, and takes the note off the list. Such a note is never
-- freed, which costs 64 bytes for each dropped call.
--
--   before (18 bytes)                          after (18 bytes)
--   lea  rax, the base class's table
--   mov  rbx, rcx                              mov  rbx, rcx
--   mov  [rcx], rax                            mov  [rcx+28h], rcx       ; where the point goes
--                                              mov  [rcx+30h], rcx       ; where the flag goes
--   test dl, 1                                 cmp  byte [rcx+38h], 1    ; answered?
--   jz   done                                  jne  done                 ; no, keep it
--                                              nop
--   mov  edx, 40h                              mov  edx, 40h
--   call operator delete                       call operator delete
-- done:                                        done:
--
-- (dl is always 1, as only the manager deletes these notes, and nobody reads the table of a deleted one.)
--
-- A second way to the same fault: while the cave has no paths yet, a call is answered with "no point" at once and its
-- note stays on the list. The three functions that do so now mark the note as answered with a 2 instead of a 1. That
-- counts as answered for everybody else, and the code above keeps the note.
--
-- The note's class is found through its constructor, and the bytes of its delete function are checked before anything is
-- written. No stack, unwind or gameplay changes.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt should show one "pathfinder_crash_fix: dropped call: patched at ..." line and three
--          "pathfinder_crash_fix: call without paths: patched at ..." lines.

local CONSTRUCTOR =
    '48 8D 05 ?? ?? ?? ?? 48 8B F1 48 89 01 49 8B F9 48 8B 42 08 ' ..      -- lea rax, the class's table / mov [rcx], rax
    '49 8B D8 48 89 41 08 8B 02 89 41 10 48 83 C1 14 48 8B 52 10 ' ..
    'E8 ?? ?? ?? ?? 48 8B 44 24 50 48 89 46 30 48 8B C6 ' ..               -- +30h: where the flag goes
    '48 89 5E 20 48 8B 5C 24 30 48 89 7E 28 C6 46 38 00'                   -- the request, where the point goes, answered

-- push rbx / sub rsp, 20h / lea rax, base table / mov rbx, rcx / mov [rcx], rax / test dl, 1 / jz done /
-- mov edx, 40h / call operator delete / done: mov rax, rbx
local DELETE = { 0x40, 0x53, 0x48, 0x83, 0xEC, 0x20, 0x48, 0x8D, 0x05, -1, -1, -1, -1, 0x48, 0x8B, 0xD9, 0x48, 0x89, 0x01,
                 0xF6, 0xC2, 0x01, 0x74, 0x0A, 0xBA, 0x40, 0x00, 0x00, 0x00, 0xE8, -1, -1, -1, -1, 0x48, 0x8B, 0xC3 }

local SITE = 6      -- its start -> the 18 bytes
local KEEP = { 0x48, 0x8B, 0xD9,                -- mov  rbx, rcx
               0x48, 0x89, 0x49, 0x28,          -- mov  [rcx+28h], rcx
               0x48, 0x89, 0x49, 0x30,          -- mov  [rcx+30h], rcx
               0x80, 0x79, 0x38, 0x01,          -- cmp  byte [rcx+38h], 1
               0x75, 0x0B,                      -- jne  done
               0x90 }                           -- nop

local WITHOUT_PATHS =
    '48 8B ?? 28 48 8D 44 24 ?? F2 0F 10 00 8B 40 08 F2 0F 11 01 89 41 08 ' ..   -- the point goes where +28h says
    'C6 ?? 38 01'                                                               -- mov byte [note+38h], 1

local function number(ctx, at, bytes)
    local n = 0
    for i = 0, bytes - 1 do n = n | ctx[at + i] << 8 * i end
    return n
end

return {
    pathfinder_dropped_call = {
        pattern = CONSTRUCTOR,
        match = function(ctx)
            local base = ctx:address()
            local rel = number(ctx, base + 3, 4)
            if rel >= 0x80000000 then rel = rel - 0x100000000 end
            local delete = number(ctx, base + 7 + rel, 8)       -- the first function in the class's table

            for i = 1, #DELETE do
                if DELETE[i] >= 0 and ctx[delete + i - 1] ~= DELETE[i] then
                    print(('pathfinder_crash_fix: dropped call: %X unrecognised, NOTHING written'):format(delete))
                    return
                end
            end
            for i = 1, #KEEP do ctx[delete + SITE + i - 1] = KEEP[i] end
            print(('pathfinder_crash_fix: dropped call: patched at %X'):format(delete + SITE))
        end
    },
    pathfinder_call_without_paths = {
        pattern = WITHOUT_PATHS,
        match = function(ctx)
            local base = ctx:address()
            local from, to = ctx[base + 2], ctx[base + 24]
            if from >> 3 ~= 9 or to >> 3 ~= 8 or from & 7 ~= to & 7 then       -- not one and the same note
                print(('pathfinder_crash_fix: call without paths: %X unrecognised, NOTHING written'):format(base))
                return
            end
            ctx[base + 26] = 2
            print(('pathfinder_crash_fix: call without paths: patched at %X'):format(base + 26))
        end
    }
}
