local origin = Vector( 0, 0, 0 )
local angles = Angle( 0, 0, 0 )

local function getHitboxFraction( target, hitbox, hitboxSet, rayStart, rayEnd )
    local bone = target:GetHitBoxBone( hitbox, hitboxSet )
    if not bone or bone < 0 then return end

    local matrix = target:GetBoneMatrix( bone )
    local inverse = matrix and matrix:GetInverse()
    if not inverse then return end

    local mins, maxs = target:GetHitBoxBounds( hitbox, hitboxSet )
    if not mins or not maxs then return end

    -- Test in bone space so bone rotation and scale are both respected.
    local localStart = inverse * rayStart
    local localEnd = inverse * rayEnd

    local _, _, fraction = util.IntersectRayWithOBB(
        localStart, localEnd - localStart, origin, angles, mins, maxs
    )

    return fraction
end

return function( target, hitGroup, rayStart, direction, maxDistance, getMultiplier, debugPrint )
    local initialScale = getMultiplier( hitGroup )
    if not direction or direction:LengthSqr() == 0 then
        debugPrint( "FALLBACK", nil, "missing or zero direction | keeping=%.3fx", initialScale )

        return hitGroup, initialScale
    end

    local hitboxSet = target:GetHitboxSet()
    if not hitboxSet then
        debugPrint( "FALLBACK", nil, "no hitbox set | keeping=%.3fx", initialScale )

        return hitGroup, initialScale
    end

    local count = target:GetHitBoxCount( hitboxSet ) or 0
    if count == 0 then
        debugPrint( "FALLBACK", nil, "no hitboxes | keeping=%.3fx", initialScale )

        return hitGroup, initialScale
    end

    local distance = target:BoundingRadius() * 2
    if maxDistance then distance = math.min( distance, maxDistance ) end
    if distance <= 0 then
        debugPrint( "FALLBACK", nil, "no remaining distance (%.2f) | keeping=%.3fx", distance, initialScale )

        return hitGroup, initialScale
    end

    -- Continue through this target only, stopping at world geometry or another solid entity.
    local obstruction = util.TraceLine( {
        start = rayStart,
        endpos = rayStart + direction:GetNormalized() * distance,
        mask = MASK_SHOT,
        filter = target,
    } )
    debugPrint( "TRACE", nil, "distance=%.2f | fraction=%.3f | startSolid=%s | obstruction=%s",
        distance, obstruction.Fraction, tostring( obstruction.StartSolid ), tostring( obstruction.Entity ) )
    if obstruction.StartSolid then
        debugPrint( "FALLBACK", nil, "continuation starts solid | keeping=%.3fx", initialScale )

        return hitGroup, initialScale
    end

    local intersections = {}

    -- Hitbox indexes do not represent the order along the bullet's path.
    for hitbox = 0, count - 1 do
        local candidate = target:GetHitBoxHitGroup( hitbox, hitboxSet )
        local scale = getMultiplier( candidate )
        if scale and candidate ~= hitGroup then
            local fraction = getHitboxFraction( target, hitbox, hitboxSet, rayStart, obstruction.HitPos )
            if fraction then
                intersections[#intersections + 1] = {
                    hitGroup = candidate,
                    hitbox = hitbox,
                    scale = scale,
                    fraction = fraction,
                }
            end
        end
    end

    table.sort( intersections, function( a, b )
        if a.fraction == b.fraction then return a.hitbox < b.hitbox end

        return a.fraction < b.fraction
    end )

    local seen = { [hitGroup] = true }
    local highestScale = initialScale
    local totalScale = initialScale
    local groupCount = 1

    -- Only strictly increasing multipliers contribute as the bullet travels forward.
    for _, intersection in ipairs( intersections ) do
        local candidate = intersection.hitGroup
        local scale = intersection.scale
        if not seen[candidate] then
            seen[candidate] = true
            if scale > highestScale then
                highestScale = scale
                totalScale = totalScale + scale
                groupCount = groupCount + 1
                debugPrint( "INCLUDE", candidate, "hitbox=%d | fraction=%.3f | multiplier=%.3fx",
                    intersection.hitbox, intersection.fraction, scale )
            else
                debugPrint( "SKIP", candidate, "multiplier=%.3fx <= highest=%.3fx", scale, highestScale )
            end
        end
    end

    local averageScale = totalScale / groupCount
    debugPrint( "AVERAGE", nil, "initial=%.3fx | groups=%d | total=%.3f | result=%.3fx",
        initialScale, groupCount, totalScale, averageScale )

    return hitGroup, averageScale
end
