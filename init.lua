geodes_lib = {}

local function set_geode_node(pos, node)
    local original_node = core.get_node(pos)
    if original_node.name ~= "air" then
        core.set_node(pos, node)
    end
end

local function generate_geode(pos, radius, inner, inner_alt, inner_alt_chance, shell, cavity)
    local total_radius = radius+1+#(shell)
    --generate shell
    for _, layer in ipairs(shell) do
        for x = -total_radius, total_radius do
            for y = -total_radius, total_radius do
                for z = -total_radius, total_radius do
                    if vector.distance(vector.new(x, y, z), vector.new()) < total_radius then
                        set_geode_node(pos + vector.new(x, y, z), {name = layer})
                    end
                end
            end
        end
        total_radius = total_radius-1
    end
    --generate core
    for x = -total_radius, total_radius do
        for y = -total_radius, total_radius do
            for z = -total_radius, total_radius do
                if vector.distance(vector.new(x, y, z), vector.new()) < total_radius then
                    if math.random(1, inner_alt_chance) == 1 then
                        set_geode_node(pos + vector.new(x, y, z), {name = inner_alt})
                    else
                        set_geode_node(pos + vector.new(x, y, z), {name = inner})
                    end
                end
            end
        end
    end
    total_radius = total_radius-1
    --generate cavity
    local span = cavity.span > 0 and math.random(-cavity.span, cavity.span) or 0
    for x = -total_radius, total_radius do
        for y = -total_radius, total_radius do
            for z = -total_radius, total_radius do
                if vector.distance(vector.new(x, y, z), vector.new()) < total_radius then
                    if y <= ((cavity.threshold * 0.01) + (span * 0.01)) * (total_radius * 2) - total_radius then
                        core.set_node(pos + vector.new(x, y, z), {name = cavity.lower_fill})
                    else
                        core.set_node(pos + vector.new(x, y, z), {name = cavity.upper_fill})
                    end
                end
            end
        end
    end
end

function geodes_lib:register_geode(data)
    local wherein = data.wherein or "mapgen_stone"
    local y_min = data.y_min
    local y_max = data.y_max
    local scarcity = data.scarcity
    local cavity = data.cavity or { lower_fill = "air", upper_fill = "air", threshold = 100, span = 0 }
    local inner = data.inner
    local inner_alt = data.inner_alt
    local inner_alt_chance = data.inner_alt_chance
    local shell = data.shell or {}
    local radius_min = data.radius_min
    local radius_max = data.radius_max
    local generation_chance = data.generation_chance or 100
    local id = data.id or ""
    
    local ore = core.registered_nodes[inner]

    if id then
        id = "_" .. id
    end
    
    core.register_node(inner.."_technical_mapgen"..id, {
        description = ore.description .. " Geode",
        tiles = ore.tiles,
    	groups = {not_in_creative_inventory = 1}
    })
    
    core.register_ore({
        ore_type = "scatter",
        ore = inner.."_technical_mapgen"..id,
        wherein = wherein,
        clust_scarcity = scarcity*scarcity*scarcity,
        clust_num_ores = 1,
        clust_size = 1,
        y_min = y_min,
        y_max = y_max,
    })
    core.register_lbm({
        label = "Generate geodes",
        name = inner.."_geode_generation"..id,
        nodenames = inner.."_technical_mapgen"..id,
        run_at_every_load = true,
        action = function(pos, node)
            -- Check if the action should be taken
            if math.random(1, 100) <= generation_chance then
                local radius = math.random(radius_min,radius_max)
                generate_geode(pos, radius, inner, inner_alt, inner_alt_chance, shell, cavity)
            else
                -- Revert the node back to wherein state
                core.set_node(pos, {name = wherein})
            end
        end,
    })
end

