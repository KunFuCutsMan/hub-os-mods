---@type Lib
local Lib                    = require('state_machine.lua')

local TEXTURE                = Resources.load_texture("CutManScissors.png")
local ANIMATION_PATH         = _folder_path .. "CutManScissors.animation"

local ANIM_STATE_MOVE_UP     = "MOVE_UP"
local ANIM_STATE_MOVE_LEFT   = "MOVE_LEFT"
local ANIM_STATE_MOVE_DOWN   = "MOVE_DOWN"
local ANIM_STATE_MOVE_RIGHT  = "MOVE_RIGHT"

local LIFETIME_TIMER         = 1536 -- Frames where the scissor is alive
local SLIDE_TIMER            = 40   -- Frames needed to slide to another tile
local COOLDOWN_TIMER         = 60   -- Frames to wait for moving again
-- Percentage needed to move to another tile if we take SLIDE_TIMER frames to fully move
local SWITCH_IN_PROGRESS_BAR = 3 / 4

--- @param e Entity
local function is_entity_scissor(e)
    local name = e:name()
    return e and (name:find("kunfucutsman") or -1) >= 0 and (name:find("Scissor") or -1) >= 0
end

--- Finds a tile at the back row (in reference to where the user is facing)
--- that is shareable, with a preference to the top row
--- @param user Entity
--- @return Tile | nil
local function find_back_tile(user)
    local back_tiles = {}

    local x = Field.width() - 2
    if user:facing() == Direction.Left then
        x = 1
    end

    for y = 1, Field.height() - 1 do
        local tile = Field.tile_at(x, y)

        if tile and tile:is_shareable() and not tile:is_edge() then
            table.insert(back_tiles, tile)
        end
    end

    if back_tiles[1] then
        return back_tiles[1]
    end

    return nil
end

---
---@param animation Animation
---@param state ScissorState
local function change_animation_state(animation, state)
    -- Change anim state
    if state.facing == Direction.Down then animation:set_state(ANIM_STATE_MOVE_DOWN) end
    if state.facing == Direction.Left then animation:set_state(ANIM_STATE_MOVE_LEFT) end
    if state.facing == Direction.Up then animation:set_state(ANIM_STATE_MOVE_UP) end
    if state.facing == Direction.Right then animation:set_state(ANIM_STATE_MOVE_RIGHT) end

    animation:set_playback(Playback.Loop)
end

--- Spawn the scissor and do all the boilerplate necessary
--- @param user Entity
--- @param card_props CardProperties
--- @param tile Tile
local function spawn_scissor(user, card_props, tile)
    local hit_props = HitProps.from_card(card_props, user:context())
    local scissor = Obstacle.new(user:team())
    scissor:set_name(card_props.package_id)
    scissor:set_texture(TEXTURE)
    scissor:set_never_flip(false)
    scissor:set_facing(Direction.Down)
    scissor:set_hit_props(hit_props)
    scissor:set_tile_highlight(Highlight.Flash)
    scissor:ignore_negative_tile_effects(true)
    scissor:ignore_hole_tiles(true)
    scissor:set_auto_reserve(true)

    local animation = scissor:animation()
    animation:load(ANIMATION_PATH)
    animation:set_state(ANIM_STATE_MOVE_DOWN)
    animation:set_playback(Playback.Loop)

    local timer = 0
    local slide_cooldown_timer = 0

    local state = Lib.States.ClockwiseDown

    local function update()
        -- Update our counters
        if timer < LIFETIME_TIMER then
            timer = timer + 1
        else
            scissor.on_update_func = nil
            scissor:delete()
        end

        if slide_cooldown_timer <= COOLDOWN_TIMER then slide_cooldown_timer = slide_cooldown_timer + 1 end

        -- Scissors can't float on nothingness!
        local current_tile = scissor:current_tile()
        if current_tile:is_edge() then return scissor:delete() end

        -- Get ready to move
        if slide_cooldown_timer > COOLDOWN_TIMER and not scissor:is_sliding() then
            slide_cooldown_timer = 0
            state = state:next(scissor)
            change_animation_state(animation, state)

            -- We're ready to move
            if state.facing ~= Direction.None then
                local next_tile = scissor:current_tile():get_tile(state.facing, 1)
                scissor:slide(next_tile, SLIDE_TIMER)
            end
        end

        if slide_cooldown_timer == SLIDE_TIMER * 0.75 then
            scissor:attack_tile()
        end
    end

    scissor.on_update_func = update

    scissor.on_delete_func = function()
        Field.spawn(Explosion.new(), scissor:current_tile())
        scissor:erase()
    end

    scissor.can_move_to_func = function(next_tile)
        local current_tile = scissor:current_tile()
        local isTileFromSameTeam = current_tile:team() == next_tile:team()
        local isTileWithObstacle = #next_tile:find_obstacles(function(o)
            return o:hittable() and o:owner() ~= nil
        end) > 0
        local isScissorIsOnTheWay = #next_tile:find_entities(function(entity)
            return entity:id() ~= scissor:id() and is_entity_scissor(entity)
        end) > 0 or false

        return not next_tile:is_edge() and isTileFromSameTeam and not isTileWithObstacle and not isScissorIsOnTheWay
    end

    Field.spawn(scissor, tile)
    return scissor
end

--- @param newest Entity
local function check_number_of_scissors(newest)
    local scissors_from_same_team = Field.find_entities(function(entity)
        return entity and newest:id() ~= entity:id() and newest:team() == entity:team() and is_entity_scissor(entity)
    end)

    if scissors_from_same_team and #scissors_from_same_team >= 2 then
        -- Problem solved. No more than two scissors belonging from the same team
        scissors_from_same_team[1]:delete()
    end
end

---@param user Entity
---@param card_properties CardProperties
function card_init(user, card_properties)
    local action = Action.new(user)
    action:set_lockout(ActionLockout.new_sequence())

    action.on_execute_func = function()
        local tile = find_back_tile(user)
        if not tile then return end

        local scissor = spawn_scissor(user, card_properties, tile)
        check_number_of_scissors(scissor)
    end
    return action
end
