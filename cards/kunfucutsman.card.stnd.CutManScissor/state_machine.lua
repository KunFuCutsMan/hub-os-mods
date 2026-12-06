---@enum ClockDirection
local ClockDirection = {
    Clockwise     = 0,
    AntiClockwise = 1,
}

--- @class ScissorState
--- @field str string
--- @field facing Direction
--- @field clockDirection ClockDirection
--- @field clockwise_next ScissorState
--- @field anticlockwise_next ScissorState
ScissorState         = {}
ScissorState.__index = ScissorState
function ScissorState:__tostring()
    return self.str
end

--- @param name string
--- @param facing Direction
--- @param clockDirection ClockDirection
--- @return ScissorState
function ScissorState:new(name, facing, clockDirection)
    local instance = setmetatable({}, self)
    instance.str = name
    instance.facing = facing
    instance.clockDirection = clockDirection
    instance.__tostring = function() return instance.str end
    return instance
end

--- @param state ScissorState
function ScissorState:set_clockwise_next(state)
    self.clockwise_next = state
    return self
end

--- @param state ScissorState
function ScissorState:set_anticlockwise_next(state)
    self.anticlockwise_next = state
    return self
end

---Checks if the scissor can move somewhere as determined by `can_advance_to_tile()`
---@param current_tile Tile
---@param scissor Entity
---@return boolean
local function can_move_somewhere(current_tile, scissor)
    local up = current_tile:get_tile(Direction.Up, 1)
    local left = current_tile:get_tile(Direction.Left, 1)
    local down = current_tile:get_tile(Direction.Down, 1)
    local right = current_tile:get_tile(Direction.Right, 1)

    return (up and scissor:can_move_to(up))
        or (left and scissor:can_move_to(left))
        or (right and scissor:can_move_to(right))
        or (down and scissor:can_move_to(down))
        or false
end

---Reset the state machine in the case that we have `States.None`
---
---If it cannot fix the state, it will wait by returning `States.None`.
---Surely this will not shoot me on the foot
---@param current_tile Tile
---@param scissor Entity
---@return ScissorState
function ScissorState:reset_state(current_tile, scissor)
    local up = current_tile:get_tile(Direction.Up, 1)
    local left = current_tile:get_tile(Direction.Left, 1)
    local down = current_tile:get_tile(Direction.Down, 1)
    local right = current_tile:get_tile(Direction.Right, 1)

    if up and scissor:can_move_to(up) then return States.ClockwiseUp end
    if left and scissor:can_move_to(left) then return States.ClockwiseLeft end
    if down and scissor:can_move_to(down) then return States.ClockwiseDown end
    if right and scissor:can_move_to(right) then return States.ClockwiseRight end

    return States.None
end

---Obtain the next state
---@param scissor Entity The scissor knows where it currently is, and if it can move to a tile near it
---@return ScissorState
function ScissorState:next(scissor)
    local current_tile = scissor:current_tile()
    --print("State is", current_tile:x(), current_tile:y(), self, self:scissor():id())
    if self.facing == Direction.None or not can_move_somewhere(current_tile, scissor) then
        --print("Resetting state")
        return self:reset_state(current_tile, scissor)
    end

    local next_tile = current_tile:get_tile(self.facing, 1)
    if not next_tile then
        --print("No tile found")
        return States.None
    end

    -- If you can advance forward, do it
    if scissor:can_move_to(next_tile) then
        --print("Advancing forwards as", self)
        return self
    end

    local direction = self.clockDirection == ClockDirection.Clockwise and self.clockwise_next or
        self.anticlockwise_next
    --print("Direction found:", direction.str)

    local future_tile = current_tile:get_tile(direction.facing, 1)

    if future_tile and scissor:can_move_to(future_tile) then
        --print("Turned successfully to", direction)
        return direction
    end

    local otherDirection = self.clockDirection ~= ClockDirection.Clockwise and self.clockwise_next or
        self.anticlockwise_next
    --print("Turning around toward", otherDirection)

    -- This state does not currently know the scissor, so we pass it down
    return otherDirection:next(scissor)
end

---Calculate the offset needed based on the current time advanced
---@param from integer Initial number
---@param to integer Final number
---@param t integer
---@param t_max integer
---@return integer
local function calculate_offset(from, to, t, t_max)
    return from + math.ceil((to - from) * t / t_max)
end

---Calculates the offset needed to move from the tile `scissor` is at **out** to another tile.
---@param t_step integer Amount of time passed. `0 < t_step <= max_step`
---@param max_step integer Maximum amount of time that needs to passed, and is the basis `t_step` is compared of
---@return integer x_offset
---@return integer y_offset
function ScissorState:calculate_offset_out(t_step, max_step)
    local x_offset, y_offset = 0, 0
    if self.facing == Direction.None then
        return x_offset, y_offset
    end

    local tile_width = Tile:width()
    local tile_height = Tile:height()

    if self.facing == Direction.Right then
        x_offset = calculate_offset(0, tile_width, t_step, max_step)
    end
    if self.facing == Direction.Down then
        y_offset = calculate_offset(0, tile_height, t_step, max_step)
    end
    if self.facing == Direction.Left then
        x_offset = -calculate_offset(0, tile_width, t_step, max_step)
    end
    if self.facing == Direction.Up then
        y_offset = -calculate_offset(0, tile_height, t_step, max_step)
    end

    return x_offset, y_offset
end

---Calculates the offset needed to from another tile **into** the tile `scissor` is at.
---@param t_step integer Amount of time passed. `0 < t_step <= max_step`
---@param max_step integer Maximum amount of time that needs to passed, and is the basis `t_step` is compared of
---@return integer x_offset
---@return integer y_offset
function ScissorState:calculate_offset_in(t_step, max_step)
    local x_offset, y_offset = 0, 0
    if self.facing == Direction.None then
        return x_offset, y_offset
    end

    local tile_width = Tile:width()
    local tile_height = Tile:height()

    if self.facing == Direction.Right then
        x_offset = calculate_offset(0, tile_width, t_step, max_step) - tile_width
    end
    if self.facing == Direction.Down then
        y_offset = calculate_offset(0, tile_height, t_step, max_step) - tile_height
    end
    if self.facing == Direction.Left then
        x_offset = tile_width - calculate_offset(0, tile_width, t_step, max_step)
    end
    if self.facing == Direction.Up then
        y_offset = tile_height - calculate_offset(0, tile_height, t_step, max_step)
    end

    return x_offset, y_offset
end

--- @class States
States = {
    None = ScissorState:new("None", Direction.None, ClockDirection.Clockwise),
    ClockwiseDown = ScissorState:new("ClockwiseDown", Direction.Down, ClockDirection.Clockwise),
    ClockwiseLeft = ScissorState:new("ClockwiseLeft", Direction.Left, ClockDirection.Clockwise),
    ClockwiseRight = ScissorState:new("ClockwiseRight", Direction.Right, ClockDirection.Clockwise),
    ClockwiseUp = ScissorState:new("ClockwiseUp", Direction.Up, ClockDirection.Clockwise),
    AntiClockwiseDown = ScissorState:new("AntiClockwiseDown", Direction.Down, ClockDirection.AntiClockwise),
    AntiClockwiseLeft = ScissorState:new("AntiClockwiseLeft", Direction.Left, ClockDirection.AntiClockwise),
    AntiClockwiseRight = ScissorState:new("AntiClockwiseRight", Direction.Right, ClockDirection.AntiClockwise),
    AntiClockwiseUp = ScissorState:new("AntiClockwiseUp", Direction.Up, ClockDirection.AntiClockwise),
}

States.None
    :set_clockwise_next(States.None)
    :set_anticlockwise_next(States.None)
States.ClockwiseDown
    :set_clockwise_next(States.ClockwiseLeft)
    :set_anticlockwise_next(States.AntiClockwiseRight)
States.ClockwiseLeft
    :set_clockwise_next(States.ClockwiseUp)
    :set_anticlockwise_next(States.AntiClockwiseDown)
States.ClockwiseUp
    :set_clockwise_next(States.ClockwiseRight)
    :set_anticlockwise_next(States.AntiClockwiseLeft)
States.ClockwiseRight
    :set_clockwise_next(States.ClockwiseDown)
    :set_anticlockwise_next(States.AntiClockwiseUp)
States.AntiClockwiseDown
    :set_clockwise_next(States.ClockwiseLeft)
    :set_anticlockwise_next(States.AntiClockwiseRight)
States.AntiClockwiseLeft
    :set_clockwise_next(States.ClockwiseUp)
    :set_anticlockwise_next(States.AntiClockwiseDown)
States.AntiClockwiseUp
    :set_clockwise_next(States.ClockwiseRight)
    :set_anticlockwise_next(States.AntiClockwiseLeft)
States.AntiClockwiseRight
    :set_clockwise_next(States.ClockwiseDown)
    :set_anticlockwise_next(States.AntiClockwiseUp)

--- @class Lib
local Lib = {}
Lib.States = States
return Lib
