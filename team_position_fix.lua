-- bitfix/team_position_fix.lua       OPTIONAL: it ends a trick that players use. For whoever hosts, or plays alone
--
-- READ THIS FIRST. At the end of a mission the drop pod lands at a certain distance from "the team". When the team was
-- spread out, the game often took the wrong place for it, and many teams use that on purpose: a scout runs some 150 m
-- away alone, the button is pressed, the pod keeps its distance from the scout and comes down beside the others.
-- WITH THIS FILE THAT NO LONGER WORKS: the pod keeps its distance from where most of the team stands. If you like the
-- trick, or play with people who count on it, leave this file out. No other file here needs it.
--
-- The game sorts the dwarves into groups of those who are near each other and means to take the group with the most of
-- them. It never remembers how many the greatest so far had, so it takes the last group it looks at, even a single
-- dwarf. Besides the drop pod that place decides where things that come during a mission look for a spot, which plague
-- hearts send worms, and where a hacked patrol bot goes when it follows the team. Now the greatest group counts, and
-- of equal ones the first.
--
--   7250  for each group: if (0 < its dwarves) take it
--      -> for each group: if (most < its dwarves) most = its dwarves, take it
--
-- INSTALL: drop this file in  <Deep Rock Galactic>/FSD/Binaries/Win64/bitfix/
-- CHECK:   bitfix.txt beside that folder should say "team_position_fix: greatest group: patched at ...".

local emit, target      -- both at the end of the file

local FIXES = {
    {
        what = 'greatest group',
        -- UPlayerProximityTracker::TickComponent: which group is the team (ecx and r9d start at 0, r8d is how many)
        '45 85 C0 7E 27 49 8B 14 24 48 83 C2 18 0F 1F 84 00 00 00 00 00 83 3A 00 48 8D 52 20 8B C1 41 0F ' ..
        '4E C1 FF C1 44 8B C8 41 3B C8 7C E9 45 89 8D ?? ?? ?? ??',
        write = function(ctx, at)
            emit(ctx, at + 5,
                '49 8B 14 24 48 83 C2 18 33 C0',        -- mov rdx, [r12] / add rdx, 18h / xor eax, eax: the most so far
                '3B 02 7D 05',                          -- next: cmp eax, [rdx] / jge: no more than that
                '8B 02 44 8B C9',                       -- mov eax, [rdx] / mov r9d, ecx: take this one
                'FF C1 48 83 C2 20 41 3B C8 7C EC',     -- inc ecx / add rdx, 20h / cmp ecx, r8d / jl next
                '66 0F 1F 84 00 00 00 00 00')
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

return rules('team_position_fix', FIXES)
