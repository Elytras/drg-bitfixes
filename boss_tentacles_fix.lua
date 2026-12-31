-- bitfix/boss_tentacles_fix.lua
--
-- Two bosses with tentacles that let you off lightly. This makes both fights harder, so it is a file of its own. Only who
-- hosts (or plays alone) needs it.
--
-- lost arm: once one arm of the Rival Nemesis was destroyed, the other left the dwarf alone whom that arm had been after,
-- for the rest of the fight. The two share out the dwarfs through a list in the body, and a dead arm never gave its one
-- back. Now it does when it dies:
--
--   1478  tell of the arm's end   ->   body->LeaveTarget(whom it was after); tell of the arm's end
--
-- spikes: the Walking Plagueheart stood still for 3.5 seconds more after the last of his lines of spikes, with his
-- tentacles in the ground. That wait is marked as one to skip after the last line, but the game asked for a line beyond
-- the last, which never comes:
--
--   733E  loop > loops - 1   ->   loop >= loops - 1
--
-- The new code for the arm takes the room of a function of the game that does nothing.
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should have two lines, "boss_tentacles_fix: lost arm: patched at ..." and
--          "boss_tentacles_fix: spikes: patched at ...".
--
local emit, target      -- both at the end of the file

-- The game has some functions that only built a line for the debug screen, which the shipped game leaves out: nobody needs
-- them. `length` is their line's and `next` the code behind them, which tell one from another. They give their stack back
-- as they took it, so new code that takes as much has room there, from the fifth byte on; the function itself becomes a ret.
local function only_a_line(length, next)
    return (('48 83 EC 58 33 C0 48 8D 4C 24 40 48 89 44 24 40 48 89 44 24 48 8D 50 LL E8 ?? ?? ?? ?? 8B 54 24 48 8D 42 LL ' ..
        '89 44 24 48 3B 44 24 4C 7E 0A 48 8D 4C 24 40 E8 ?? ?? ?? ?? 48 8B 4C 24 40 4C 8D 05 ?? ?? ?? ?? 41 B9 LL 00 ' ..
        '00 00 B8 3F 00 00 00 41 8B D1 66 89 44 24 20 E8 ?? ?? ?? ?? 44 8B 0D ?? ?? ?? ?? 48 8D 05 ?? ?? ?? ?? F3 0F ' ..
        '10 15 ?? ?? ?? ?? BA FF FF FF FF 48 8B 0D ?? ?? ?? ?? 48 89 44 24 30 48 8D 44 24 40 C6 44 24 28 01 48 89 44 ' ..
        '24 20 E8 ?? ?? ?? ?? 48 8B 4C 24 40 48 85 C9 74 05 E8 ?? ?? ?? ?? 48 83 C4 58 C3 CC CC CC CC CC ' .. next)
        :gsub('LL', ('%02X'):format(length)))
end

local FIXES = {
    {
        what = 'lost arm',
        -- ATerminatorTentacle::OnDeathEvent: its state is Dead, and that is told
        '40 53 48 83 EC 20 48 8B D9 C6 81 30 05 00 00 03 48 81 C1 A8 04 00 00 33 D2 E8 ?? ?? ?? ?? B2 03 48 8B CB 48 ' ..
        '83 C4 20 5B E9 ?? ?? ?? ??',
        -- UBTService_FindClosest::TickNode: the body is the pawn itself or the actor it is a part of; it lets go of a target
        'E8 ?? ?? ?? ?? 48 8B D0 48 8B CF E8 ?? ?? ?? ?? 48 8B D8 48 85 C0 75 41 48 8B CF E8 ?? ?? ?? ?? 48 85 C0 0F ' ..
        '84 63 02 00 00 48 8B CF E8 ?? ?? ?? ?? 48 8B D8 48 85 C0 0F 84 4F 02 00 00 E8 ?? ?? ?? ?? 48 8B D0 48 8B CB ' ..
        'E8 ?? ?? ?? ?? 48 8B D8 48 85 C0 0F 84 33 02 00 00 4C 8B C3 48 8B D7 49 8B CF E8 ?? ?? ?? ?? 4C 8B F0 4D 85 ' ..
        'E4 74 0D 4C 8B 03 49 8B D4 48 8B CB 41 FF 50 18',
        -- UAIBlueprintHelperLibrary::GetBlackboard
        '40 53 48 83 EC 20 48 8B D9 48 85 C9 74 6E 48 89 7C 24 30 E8 ?? ?? ?? ?? 48 8B 53 10 4C 8D 40 30 48 63 40 38 ' ..
        '3B 42 38 7F 33 48 8B C8 48 8B 42 30 4C 39 04 C8 75 26 48 8B BB 58 02 00 00',
        -- AConvertedRobotController::Tick asks its blackboard for the object "Target"
        '48 8B 8B F8 02 00 00 48 8D 15 ?? ?? ?? ?? 48 89 74 24 60 E8 ?? ?? ?? ?? 48 8B F0 48 85 C0 0F 84 56 01 00 00',
        only_a_line(0x1B, '48 89 5C 24'),                               -- ADroneControllerBase::OnPlayerSalute
        write = function(ctx, dies, body, blackboard, robot, room)
            local tell, code = target(ctx, dies + 0x29), room + 4
            local done = code + 0x60
            ctx[room] = 0xC3
            local e = emit(ctx, code,
                '48 83 EC 58 48 89 4C 24 50 E8', target(ctx, body + 0x1C),      -- the arm / GetParentActor
                '48 85 C0 74', ('%02X'):format(done - code - 0x13),             -- a part of nobody
                '48 89 44 24 48 E8', target(ctx, body + 1),                     -- UMultiTargeter's class
                '48 8B D0 48 8B 4C 24 48 E8', target(ctx, body + 0xC),          -- as IMultiTargeter
                '48 85 C0 74', ('%02X'):format(done - code - 0x2F),
                '48 89 44 24 40 48 8B 4C 24 50 E8', blackboard,
                '48 85 C0 74', ('%02X'):format(done - code - 0x43),
                '48 8B C8 48 8D 15', target(ctx, robot + 0xA), 'E8', target(ctx, robot + 0x14),
                '48 8B D0 48 8B 4C 24 40 48 8B 01 FF 50 18',                    -- body->LeaveTarget(target)
                -- done:
                '48 8B 4C 24 50 B2 03 48 83 C4 58 E9', tell)
            assert(e == done + 0x10)
            emit(ctx, dies + 0x29, code)
        end,
    },
    {
        what = 'spikes',
        -- UWaitTask::IsDone: is this the last loop, is this its last step
        '8B 87 00 02 00 00 FF C8 39 87 04 02 00 00 7E 11 8B 87 E8 01 00 00 83 E8 02 39 87 08 02 00 00 7F 12',
        write = function(ctx, at) ctx[at + 0xE] = 0x7C end,                     -- jle -> jl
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

return rules('boss_tentacles_fix', FIXES)
