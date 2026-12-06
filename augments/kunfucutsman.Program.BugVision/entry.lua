local BUG_FRAG_PATH = "./bug_frag.png"

local sprites_table = {}

---@param entity Entity
local function find_number_of_bugs(entity)
    local bug_count = 0
    if not Player.from(entity) then return 0 end
    for _, augment in ipairs(entity:augments()) do
        if not augment:deleted() and augment:has_tag("BUG") then
            bug_count = bug_count + 1
        end
    end
    return bug_count
end

---@param entity Entity
---@param number_bugs integer
local function draw_bug_count_on_entity(entity, number_bugs)
    local entity_sprite = entity:sprite()
    local str_number_bugs = tostring(number_bugs)

    local sprite = entity_sprite:create_node()
    sprite:set_never_flip(true);

    local text_style = TextStyle.new_monospace("ENTITY_HP")
    local text_sprite = sprite:create_text_node(text_style, str_number_bugs)
    local textMetrics = TextStyle.measure(text_style, str_number_bugs)
    text_sprite:set_offset(0, 0)

    local bug_frag_sprite = sprite:create_node()
    bug_frag_sprite:set_texture(BUG_FRAG_PATH)
    bug_frag_sprite:set_offset(1 + textMetrics.width, 0)
    bug_frag_sprite:set_size(textMetrics.height, textMetrics.height)

    local width = textMetrics.width + 1 + bug_frag_sprite:width()

    local entity_height = entity_sprite:height()
    sprite:set_offset(math.floor(-width / 2), -entity_height)
    sprite:reveal()

    return sprite
end

---@param augment Augment
function augment_init(augment)
    local owner = augment:owner()

    local auxProp = AuxProp.new()
        :require_interval(10)
        :with_callback(function()
            local entities = Field.find_players(function(_) return true end)
            for _, entity in pairs(entities) do
                local previous_sprite = sprites_table[entity:id()]
                if previous_sprite then
                    previous_sprite:hide()
                    entity:sprite():remove_node(previous_sprite)
                end

                -- Don't wanna accidentally fumble blinding status
                if not entity:sprite():visible() then goto continue end

                local number_bugs = find_number_of_bugs(entity)
                if number_bugs == 0 then goto continue end

                local sprite = draw_bug_count_on_entity(entity, number_bugs)
                sprites_table[entity:id()] = sprite

                ::continue::
            end
        end)

    augment.on_delete_func = function()
        owner:boost_augment("BattleNetwork.Bugs.EmotionFlicker", -1)
        owner:remove_aux_prop(auxProp)
    end

    owner:add_aux_prop(auxProp)
end
