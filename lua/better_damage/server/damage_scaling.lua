local enabled = CreateConVar( "better_damage_enabled", "1", FCVAR_ARCHIVE,
    "Enable Better Damage damage scaling.", 0, 1 )
local playersEnabled = CreateConVar( "better_damage_players", "1", FCVAR_ARCHIVE,
    "Apply Better Damage damage scaling to players.", 0, 1 )
local npcsEnabled = CreateConVar( "better_damage_npcs", "1", FCVAR_ARCHIVE,
    "Apply Better Damage damage scaling to NPCs.", 0, 1 )
local debugEnabled = CreateConVar( "better_damage_debug", "0", 0,
    "Print Better Damage hitgroup selection and damage scaling to the server console.", 0, 1 )

local selectHitGroup = include( "better_damage/server/hitgroup_selection.lua" )

local hitGroups = {
    [HITGROUP_HEAD] = { name = "head", default = "2" },
    [HITGROUP_CHEST] = { name = "chest", default = "1" },
    [HITGROUP_STOMACH] = { name = "stomach", default = "1" },
    [HITGROUP_LEFTARM] = { name = "left_arm", default = "0.25" },
    [HITGROUP_RIGHTARM] = { name = "right_arm", default = "0.25" },
    [HITGROUP_LEFTLEG] = { name = "left_leg", default = "0.25" },
    [HITGROUP_RIGHTLEG] = { name = "right_leg", default = "0.25" },
}

local function debugPrint( stage, hitGroup, format, ... )
    if not debugEnabled:GetBool() then return end

    local message = string.format( format, ... )
    if hitGroup ~= nil then
        local settings = hitGroups[hitGroup]
        local name = settings and settings.name or "unmapped"
        message = string.format( "hitgroup=%s (%d) | %s", name, hitGroup, message )
    end

    print( string.format( "[Better Damage] %-8s | %s", stage, message ) )
end

local multipliers = {}

for hitGroup, settings in pairs( hitGroups ) do
    multipliers[hitGroup] = CreateConVar( "better_damage_" .. settings.name, settings.default, FCVAR_ARCHIVE,
        "Damage multiplier for " .. settings.name .. " hits (0-10; replaces player hitgroup scaling).", 0, 10 )
end

local function getMultiplier( hitGroup )
    local multiplier = multipliers[hitGroup]
    if not multiplier then return end

    local scale = multiplier:GetFloat()
    -- Reject non-finite values even if entered through an external configuration tool.
    if scale ~= scale or scale == math.huge or scale == -math.huge then return 1 end

    return math.Clamp( scale, 0, 10 )
end

local function scaleDamage( target, hitGroup, damageInfo, rayStart, direction, maxDistance )
    local damageBefore = damageInfo:GetDamage()
    debugPrint( "HIT", hitGroup, "target=%s | bullet=%s", tostring( target ),
        tostring( damageInfo:IsBulletDamage() ) )

    local scale = getMultiplier( hitGroup ) or 1
    if damageInfo:IsBulletDamage() and multipliers[hitGroup] then
        local _
        _, scale = selectHitGroup(
            target, hitGroup, rayStart, direction, maxDistance, getMultiplier, debugPrint
        )
    end

    damageInfo:ScaleDamage( scale )
    debugPrint( "DAMAGE", nil, "%.2f -> %.2f | multiplier=%.3fx", damageBefore,
        damageInfo:GetDamage(), scale )
end

local pendingPlayerDamage = setmetatable( {}, { __mode = "k" } )

hook.Add( "PlayerTraceAttack", "BetterDamage_ScalePlayerLimbs", function( ply, damageInfo, direction, trace )
    pendingPlayerDamage[ply] = nil
    if not enabled:GetBool() or not playersEnabled:GetBool() then return end
    if not damageInfo:IsBulletDamage() then return end
    if not multipliers[trace.HitGroup] then return end

    local remainingDistance
    if trace.Fraction and trace.Fraction > 0 then
        local traveled = trace.StartPos:Distance( trace.HitPos )
        remainingDistance = traveled * ( 1 / trace.Fraction - 1 )
    end

    -- Keep the trace inputs; the engine may pass a different damage-info object to the scaling hook.
    pendingPlayerDamage[ply] = {
        damage = damageInfo:GetDamage(),
        hitGroup = trace.HitGroup,
        rayStart = trace.HitPos,
        direction = direction,
        maxDistance = remainingDistance,
    }
end, HOOK_LOW )

hook.Add( "ScalePlayerDamage", "BetterDamage_ReplacePlayerHitgroupScaling", function( ply, hitGroup, damageInfo )
    local pending = pendingPlayerDamage[ply]
    pendingPlayerDamage[ply] = nil
    if not enabled:GetBool() or not playersEnabled:GetBool() then return end
    if not damageInfo:IsBulletDamage() or not multipliers[hitGroup] then return end
    if not pending or pending.hitGroup ~= hitGroup then
        debugPrint( "FALLBACK", hitGroup, "no matching player trace | leaving gamemode scaling active" )

        return
    end

    -- Apply our multiplier once, replacing any earlier ScalePlayerDamage modifiers.
    damageInfo:SetDamage( pending.damage )
    scaleDamage( ply, hitGroup, damageInfo, pending.rayStart, pending.direction, pending.maxDistance )
    debugPrint( "OVERRIDE", hitGroup, "damage=%.2f | bypassing gamemode hitgroup scaling", damageInfo:GetDamage() )

    -- False skips the remaining scaling callbacks and gamemode method without blocking damage.
    return false
end, HOOK_LOW )

hook.Add( "ScaleNPCDamage", "BetterDamage_ScaleNPCLimbs", function( npc, hitGroup, damageInfo )
    if not enabled:GetBool() or not npcsEnabled:GetBool() then return end

    -- NPCs have no PlayerTraceAttack equivalent; standard bullets push along their flight direction.
    scaleDamage( npc, hitGroup, damageInfo, damageInfo:GetDamagePosition(), damageInfo:GetDamageForce() )
end, HOOK_LOW )
