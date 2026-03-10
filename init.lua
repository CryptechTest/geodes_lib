geodes_lib = {}

local np = {
    offset = 1,
    scale = 32,
    spread = {
        x = 8,
        y = 9,
        z = 8
    }, -- Scale of features
    seed = 78831934,
    octaves = 4,
    persist = 0.5,
    lacunarity = 2.0
}

local function get_noise(pos)
    local geode_perlin = core.get_value_noise(np)
    local noise_val = geode_perlin:get_3d({
        x = pos.x,
        y = pos.y,
        z = pos.z
    })
    return noise_val
end

local function set_geode_node(pos, node, ct)
    local original_node = core.get_node(pos)
    if original_node.name ~= "air" or ct then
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
                        set_geode_node(pos + vector.new(x, y, z), {name = layer}, y < math.random(-1, 0))
                    end
                end
            end
        end
        total_radius = total_radius-1
    end
    --tally inner layer fills
    local inner_total = 0.0
    for _, layer in ipairs(inner) do
        inner_total = inner_total + layer.fill
    end
    local function get_inner(x,y,z)
        local noise = get_noise(vector.new(x, y, z))
        local fill = math.random(1, inner_total)
        local current_fill = 0
        for _, layer in ipairs(inner) do
            current_fill = current_fill + layer.fill
            local nf = noise * layer.fill * 0.01
            if nf > -0.17 and nf < 0.042 then
                return layer.name
            elseif fill <= current_fill and nf >= 0.01 then
                return layer.name
            end
        end
    end
    -- set core
    local function set_core(x,y,z)
        if math.random(1, inner_alt_chance) == 1 then
            if type(inner_alt) == 'string' then
                set_geode_node(pos + vector.new(x, y, z), {name = inner_alt})
            elseif type(inner_alt) == 'table' then
                set_geode_node(pos + vector.new(x, y, z), {name = inner_alt[math.random(#inner_alt)]}) 
            end
        else
            local fill = #inner > 1 and get_inner(x, y, z) or inner[1].name
            set_geode_node(pos + vector.new(x, y, z), {name = fill})
        end
    end
    --generate core
    for x = -total_radius, total_radius do
        for y = -total_radius, total_radius do
            for z = -total_radius, total_radius do
                if vector.distance(vector.new(x, y, z), vector.new()) < total_radius then
                    set_core(x, y, z)
                end
            end
        end
    end
    total_radius = total_radius-1
    --generate cavity
    local span = cavity.span > 0 and math.random(-cavity.span, cavity.span) or 0
    local excl_rad = math.max(3.0, total_radius / 2)
    for x = -total_radius, total_radius do
        for y = -total_radius, total_radius do
            for z = -total_radius, total_radius do
                local d = vector.distance(vector.new(x, y, z), vector.new())
                local n = get_noise(vector.new(x, y, z))
                if (d < excl_rad and d < total_radius) or (n <= 2 and d < total_radius) then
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
    local inners = data.inners
    local inner_alt = data.inner_alt
    local inner_alt_chance = data.inner_alt_chance
    local shell = data.shell or {}
    local radius_min = data.radius_min
    local radius_max = data.radius_max
    local generation_chance = data.generation_chance or 100
    local id = data.id or ""

    if not inners or type(inners) ~= "table" then
        inners = {}
        table.insert(inners, { name = inner, fill = 100 })
    end
    if not inner and #inners > 0 then
        inner = inners[1].name
    end

    if id then
        id = "_" .. id
    end

    local ore = core.registered_nodes[inner]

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
                generate_geode(pos, radius, inners, inner_alt, inner_alt_chance, shell, cavity)
            else
                -- Revert the node back to wherein state
                core.set_node(pos, {name = wherein})
            end
        end,
    })
end

