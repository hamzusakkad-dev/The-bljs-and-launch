-- name: BLJ Freeze & Launch
-- description: Freezes Mario's X/Z position so you can jump in place, store BLJ speed, and launch opposite the stick!\n\nDefault Toggle: L (Changeable to X or Y in Mod Settings).\n\nCredits: Created with coding help from Gemini. \n\n The idea came from hamza.
-- category: utility

local frozen = false
local freezeX = 0
local freezeZ = 0
local storedSpeed = 0
local launching = false

-- Mod Menu Settings
local buttonOptions = {
    { name = "L Trigger", btn = L_TRIG },
    { name = "X Button",  btn = X_BUTTON },
    { name = "Y Button",  btn = Y_BUTTON }
}
local selectedBtnIndex = 1 -- 1 = L Trigger (Default), 2 = X Button, 3 = Y Button
local speedGain = 35
local autoBLJ = false
local launchPop = 30
local enableParticles = true

local function on_button_changed(index, value)
    selectedBtnIndex = value
    hud_print("Freeze Toggle set to: " .. buttonOptions[selectedBtnIndex].name)
end

local function on_speed_gain_changed(index, value)
    speedGain = value
end

local function on_auto_blj_changed(index, value)
    autoBLJ = value
end

local function on_launch_pop_changed(index, value)
    launchPop = value
end

local function on_particles_changed(index, value)
    enableParticles = value
end

-- Register Mod Menu options
hook_mod_menu_slider("Toggle Button (1=L, 2=X, 3=Y)", selectedBtnIndex, 1, 3, on_button_changed)
hook_mod_menu_slider("BLJ Speed Per Jump", speedGain, 10, 150, on_speed_gain_changed)
hook_mod_menu_checkbox("Auto-BLJ (Hold A)", autoBLJ, on_auto_blj_changed)
hook_mod_menu_slider("Launch Upward Pop", launchPop, 0, 100, on_launch_pop_changed)
hook_mod_menu_checkbox("Boost Particles", enableParticles, on_particles_changed)

local function mario_update(m)
    -- Only affect the local player
    if m.playerIndex ~= 0 then return end

    local activeToggle = buttonOptions[selectedBtnIndex].btn

    -- Toggle freeze state when pressing the selected button (L, X, or Y)
    if (m.controller.buttonPressed & activeToggle) ~= 0 then
        frozen = not frozen
        if frozen then
            freezeX = m.pos.x
            freezeZ = m.pos.z
            storedSpeed = 0
            launching = false
            hud_print("Frozen (" .. buttonOptions[selectedBtnIndex].name .. "): Jump (Z+A) to store BLJ speed!")
        else
            -- Calculate launch direction from stick right as you unfreeze
            local rawX = m.controller.stickX
            local rawY = m.controller.stickY
            if math.abs(rawX) > 0.1 or math.abs(rawY) > 0.1 then
                local stickAngle = atan2(rawY, rawX)
                m.faceAngle.y = m.area.camera.yaw + stickAngle
            end

            -- Release all stored negative BLJ speed at once
            if storedSpeed < 0 then
                set_mario_action(m, ACT_LONG_JUMP, 0)
                m.forwardVel = storedSpeed
                m.vel.y = launchPop
                launching = true

                -- Initial launch burst particles
                if enableParticles then
                    m.particleFlags = m.particleFlags | PARTICLE_MIST_CIRCLE | PARTICLE_FIRE | PARTICLE_SPARKLES
                end

                hud_print("BLJ LAUNCH! Speed: " .. math.floor(storedSpeed))
            else
                hud_print("Unfrozen!")
            end
        end
    end

    if frozen then
        -- Lock X and Z coordinates, allow vertical jump arc
        m.pos.x = freezeX
        m.pos.z = freezeZ
        m.vel.x = 0
        m.vel.z = 0

        if autoBLJ and (m.controller.buttonDown & Z_TRIG) ~= 0 and (m.controller.buttonDown & A_BUTTON) ~= 0 then
            if m.action == ACT_LONG_JUMP_LAND or m.action == ACT_CROUCHING or m.action == ACT_CROUCH_SLIDE then
                set_mario_action(m, ACT_LONG_JUMP, 0)
            end
        end

        if m.action == ACT_LONG_JUMP and m.actionTimer == 0 then
            storedSpeed = storedSpeed - speedGain
            hud_print("Stored BLJ Speed: " .. math.floor(storedSpeed))

            -- Burst of sparkles each time you stack more speed
            if enableParticles then
                m.particleFlags = m.particleFlags | PARTICLE_SPARKLES | PARTICLE_DUST
            end
        end

        -- Subtle continuous charge sparkles once you have speed stored
        if enableParticles and storedSpeed < 0 then
            m.particleFlags = m.particleFlags | PARTICLE_SPARKLES
        end

        local rawX = m.controller.stickX
        local rawY = m.controller.stickY
        if math.abs(rawX) > 0.1 or math.abs(rawY) > 0.1 then
            local stickAngle = atan2(rawY, rawX)
            m.faceAngle.y = m.area.camera.yaw + stickAngle
        end

        m.forwardVel = 0
    elseif launching then
        -- Leave a boost trail while flying at high backward speed
        if math.abs(m.forwardVel) > 40 then
            if enableParticles then
                m.particleFlags = m.particleFlags | PARTICLE_DUST | PARTICLE_SPARKLES
            end
        else
            launching = false
        end
    end
end

hook_event(HOOK_MARIO_UPDATE, mario_update)
