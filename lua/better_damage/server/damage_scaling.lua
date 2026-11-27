local enabled = CreateConVar( "better_damage_enabled", "1", FCVAR_ARCHIVE,
    "Enable Better Damage damage scaling.", 0, 1 )
local playersEnabled = CreateConVar( "better_damage_players", "1", FCVAR_ARCHIVE,
    "Apply Better Damage damage scaling to players.", 0, 1 )
local npcsEnabled = CreateConVar( "better_damage_npcs", "1", FCVAR_ARCHIVE,
    "Apply Better Damage damage scaling to NPCs.", 0, 1 )
local preferHigherDamage = CreateConVar( "better_damage_prefer_higher_damage", "1", FCVAR_ARCHIVE,
    "Prefer a higher damage hit group along the bullet path through the same target.", 0, 1 )

local averageMultipliers = CreateConVar( "better_damage_average_multipliers", "0", FCVAR_ARCHIVE,
    "Average distinct intersected body hit groups instead of preferring the highest multiplier.", 0, 1 )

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

local multipliers = {}

for hitGroup, settings in pairs( hitGroups ) do
    multipliers[hitGroup] = CreateConVar( "better_damage_" .. settings.name, settings.default, FCVAR_ARCHIVE,
        "Additional damage multiplier for " .. settings.name .. " hits (0-10; 1 leaves damage unchanged).", 0, 10 )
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
    local scale = getMultiplier( hitGroup ) or 1
    local average = averageMultipliers:GetBool()
    if ( average or preferHigherDamage:GetBool() ) and damageInfo:IsBulletDamage() and multipliers[hitGroup] then
        local _
        _, scale = selectHitGroup(
            target, hitGroup, rayStart, direction, maxDistance, getMultiplier, average
        )
    end

    damageInfo:ScaleDamage( scale )
end

hook.Add( "PlayerTraceAttack", "BetterHitreg_ScalePlayerLimbs", function( ply, damageInfo, direction, trace )
    if not enabled:GetBool() or not playersEnabled:GetBool() then return end
    if not damageInfo:IsBulletDamage() then return end

    local remainingDistance
    if trace.Fraction and trace.Fraction > 0 then
        local traveled = trace.StartPos:Distance( trace.HitPos )
        remainingDistance = traveled * ( 1 / trace.Fraction - 1 )
    end

    scaleDamage( ply, trace.HitGroup, damageInfo, trace.HitPos, direction, remainingDistance )
end )

hook.Add( "ScaleNPCDamage", "BetterHitreg_ScaleNPCLimbs", function( npc, hitGroup, damageInfo )
    if not enabled:GetBool() or not npcsEnabled:GetBool() then return end

    -- NPCs have no PlayerTraceAttack equivalent; standard bullets push along their flight direction.
    scaleDamage( npc, hitGroup, damageInfo, damageInfo:GetDamagePosition(), damageInfo:GetDamageForce() )
end )
