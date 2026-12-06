---@type BattleNetwork6.Libraries.ChipNavi
local ChipNaviLib = require("BattleNetwork6.Libraries.ChipNavi")

local NAVI_TEXTURE = Resources.load_texture("navi_kfcman.png")
local NAVI_ANIM_PATH = _folder_path .. ("navi_kfcman.animation")

local ATTACK_ANIM_PATH = _folder_path .. ("data_frag.animation")

local TOTAL_ATTACKS = 6

---We'd like to target EVERYONE on the field, as long as they're not from out team
---
---Code taken generously from BattleNetwork6.Class02.Mega.004.Proto
---
---@param user Entity
local function locate_targets(user)
    local possible_targets = Field.find_characters(function(e)
        if user:team() ~= Team.Other then
            if e:team() == user:team() then
                return false
            end
        else
            if e:id() ~= user:id() then
                return true
            end
        end

        return e:hittable()
    end)

    table.sort(possible_targets, function(a, b)
        local a_x = a:current_tile():x()
        local b_x = b:current_tile():x()
        local a_y = a:current_tile():y()
        local b_y = b:current_tile():y()

        -- target first the targets behind the user, then go forwards
        -- prioritize opponents on the top rows
        if user:facing() == Direction.Right then
            if (a_x == b_x) then
                return a_y < b_y
            else
                return a_x < b_y
            end
        else
            if (a_x == b_x) then
                return a_y < b_y
            else
                return a_x > b_y
            end
        end
    end)

    return possible_targets
end

---comment
---@param target Entity
---@param navi Entity
---@param hit_props HitProps
local function attack_target(target, navi, hit_props)
    local spell = Spell.new(navi:team())
    spell:set_hit_props(hit_props)

    local spell_anim = spell:animation()
    spell_anim:load(ATTACK_ANIM_PATH)
    spell_anim:set_playback(Playback.Loop)

    spell.on_spawn_func = function()
        -- spawn it from the navi's tie

        -- arc it (somehow) to the target's position

        --do damage

        spell:attack_tile(target:current_tile())
    end

    Field.spawn(spell, navi:current_tile())
end

---@param user Entity
---@param props CardProperties
function card_init(user, props)
    return ChipNaviLib.create_action(user, function(action, navi)
        -- spawn KFCMan.EXE
        navi:set_texture(NAVI_TEXTURE)

        local navi_animation = navi:animation()
        navi_animation:load(NAVI_ANIM_PATH)

        -- Find enemies on field
        -- if no targets then return
        local targets = locate_targets(user)
        if #targets == 0 then
            return
        end

        -- Do cool animation

        local animation_step = action:create_step()
        animation_step.on_update_func = function()
            animation_step.on_update_func = nil

            navi_animation:set_state("CHARACTER_IDLE")

            navi_animation:on_complete(function()
                navi_animation:set_state("SHOOT_UPWARDS")
                navi_animation:on_frame(8, function()
                    -- execute shooting up audio

                    animation_step:complete_step()
                end)
            end)
        end

        local attacks_step = action:create_step()
        attacks_step.on_update_func = function()
            attacks_step.on_update_func = nil

            -- attack each target until we run out of things
            for i = 0, TOTAL_ATTACKS do
                local current_target = targets[i % #targets + 1]
                local hit_props = HitProps.from_card(props, user:context())
                attack_target(current_target, navi, hit_props)
                ChipNaviLib.create_delay_step(action, 10)
            end
        end


        -- Between all enemies, send evenly 6 data fragments
        -- Each hit has a 1/3 chance to create a bug on the entity

        -- ???

        -- Leave
    end)
end
