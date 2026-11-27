local origin = Vector( 0, 0, 0 )
local angles = Angle( 0, 0, 0 )

local function intersectsHitbox( target, hitbox, hitboxSet, rayStart, rayEnd )
    local bone = target:GetHitBoxBone( hitbox, hitboxSet )
    if not bone or bone < 0 then return false end

    local matrix = target:GetBoneMatrix( bone )
    local inverse = matrix and matrix:GetInverse()
    if not inverse then return false end

    local mins, maxs = target:GetHitBoxBounds( hitbox, hitboxSet )
    if not mins or not maxs then return false end

    -- Test in bone space so bone rotation and scale are both respected.
    local localStart = inverse * rayStart
    local localEnd = inverse * rayEnd

    return util.IntersectRayWithOBB( localStart, localEnd - localStart, origin, angles, mins, maxs ) ~= nil
end

return function( target, hitGroup, rayStart, direction, maxDistance, getMultiplier, average )
    -- Head damage requires an original head hit, which must also keep its own multiplier.
    if hitGroup == HITGROUP_HEAD then return hitGroup, getMultiplier( hitGroup ) end

    local bestGroup = hitGroup
    local bestScale = getMultiplier( hitGroup )
    if not direction or direction:LengthSqr() == 0 then return bestGroup, bestScale end

    local hitboxSet = target:GetHitboxSet()
    if not hitboxSet then return bestGroup, bestScale end

    local count = target:GetHitBoxCount( hitboxSet ) or 0
    if count == 0 then return bestGroup, bestScale end

    local distance = target:BoundingRadius() * 2
    if maxDistance then distance = math.min( distance, maxDistance ) end
    if distance <= 0 then return bestGroup, bestScale end

    -- Continue through this target only, stopping at world geometry or another solid entity.
    local obstruction = util.TraceLine( {
        start = rayStart,
        endpos = rayStart + direction:GetNormalized() * distance,
        mask = MASK_SHOT,
        filter = target,
    } )
    if obstruction.StartSolid then return bestGroup, bestScale end

    local seen = { [hitGroup] = true }
    local totalScale = bestScale
    local groupCount = 1

    for hitbox = 0, count - 1 do
        local candidate = target:GetHitBoxHitGroup( hitbox, hitboxSet )
        local scale = getMultiplier( candidate )
        if candidate ~= HITGROUP_HEAD and scale and not seen[candidate]
            and ( average or scale > bestScale )
            and intersectsHitbox( target, hitbox, hitboxSet, rayStart, obstruction.HitPos ) then
            seen[candidate] = true
            totalScale = totalScale + scale
            groupCount = groupCount + 1

            if scale > bestScale then
                bestGroup = candidate
                bestScale = scale
            end
        end
    end

    if average then return hitGroup, totalScale / groupCount end

    return bestGroup, bestScale
end
