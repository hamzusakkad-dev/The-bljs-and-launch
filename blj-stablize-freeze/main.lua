-- name: BLJ Freeze & Launch
-- description: Freezes Mario's X/Z position to jump in place, store BLJ speed, and save yourself from falls!\n\nDefault Freeze Toggle: L (Changeable in Mod Settings).\nDefault Launch Mode Toggle: D-Pad Up.\nPress D-Pad Down to clear banked speed.\n\nCredits: Created with coding help from Gemini.\n\nThe idea came from hamza.
-- category: utility

local frozen = false
local freezeX = 0
local freezeZ = 0
local storedSpeed = 0
local launching = false
local launchEnabled = true -- Toggled on/off with the separate Launch Toggle button

-- Mod Menu Settings
local buttonOptions = {
    { name = "L Trigger", btn = L_TRIG },
    { name = "X Button",  btn = X_BUTTON },
    { name = "Y Button",  btn = Y_BUTTON }
}
local launchBtnOptions = {
    { name = "D-Pad Up",   btn = U_JPAD },
    { name = "D-Pad Left", btn = L_JPAD },
    { name = "D-Pad Right",btn = R_JPAD },
    { name = "R Trigger",  btn = R_TRIG }
}
local selectedBtnIndex = 1
local selectedLaunchBtnIndex = 1
local speedGain = 35
local autoBLJ = false
local launchPop = 30
local keepSpeed = true 
local cliffSaver = true
local hyperMode = false
local enableSounds = true
local particleTheme = 1 -- 1 = Fire/Sparkles, 2 = Notes, 3 = Bubbles/Snow, 4 = Off
local launchSpin = true -- Default to spinning!

local themeNames = {
    "Fire & Sparkles",
    "Music Notes",
    "Snow & Bubbles",
    "Off"
}

-- Mod Menu Callbacks
local function on_button_changed(index, value)
    selectedBtnIndex = value
    hud_print("Freeze Toggle: " .. buttonOptions[selectedBtnIndex].name)
end

local function on_launch_btn_changed(index, value)
    selectedLaunchBtnIndex = value
    hud_print("Launch Toggle Button: " .. launchBtnOptions[selectedLaunchBtnIndex].name)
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

local function on_keep_speed_changed(index, value)
    keepSpeed = value
    if not keepSpeed and cliffSaver then
        hud_print("Note: Cliff Saver requires Keep Speed Bank ON!")
    end
end

local function on_cliff_saver_changed(index, value)
    cliffSaver = value
    if cliffSaver and not keepSpeed then
        hud_print("Turn on Keep Speed Bank to use Cliff Saver!")
    end
end

local function on_hyper_mode_changed(index, value)
    hyperMode = value
end

local function on_sounds_changed(index, value)
    enableSounds = value
end

local function on_theme_changed(index, value)
    particleTheme = value
    hud_print("Particles: " .. themeNames[particleTheme])
end

local function on_spin_changed(index, value)
    launchSpin = value
end

-- Register Mod Menu Options
hook_mod_menu_slider("Freeze Button (1=L, 2=X, 3=Y)", selectedBtnIndex, 1, 3, on_button_changed)
hook_mod_menu_slider("Launch Toggle (1=D-Up, 2=D-Left, 3=D-Right, 4=R)", selectedLaunchBtnIndex, 1, 4, on_launch_btn_changed)
hook_mod_menu_slider("BLJ Speed Per Jump", speedGain, 10, 150, on_speed_gain_changed)
hook_mod_menu_checkbox("Auto-BLJ (Hold A)", autoBLJ, on_auto_blj_changed)
hook_mod_menu_slider("Launch / Cliff Pop Upward", launchPop, 0, 100, on_launch_pop_changed)
hook_mod_menu_checkbox("Keep Speed Bank", keepSpeed, on_keep_speed_changed)
hook_mod_menu_checkbox("Cliff Saver (Needs Speed Bank)", cliffSaver, on_cliff_saver_changed)
hook_mod_menu_checkbox("Hyper-Speed Mode (5x)", hyperMode, on_hyper_mode_changed)
hook_mod_menu_checkbox("Sound Effects", enableSounds, on_sounds_changed)
hook_mod_menu_slider("Particle Theme (1-4)", particleTheme, 1, 4, on_theme_changed)
hook_mod_menu_checkbox("Helicopter Spin (Launch & Cliff Pop)", launchSpin, on_spin_changed)

-- Helper to apply chosen particle style
local function apply_particles(m, isBurst)
    if particleTheme == 4 then return end

    if particleTheme == 1 then
        if isBurst then
            m.particleFlags = m.particleFlags | PARTICLE_MIST_CIRCLE | PARTICLE_FIRE | PARTICLE_SPARKLES
        else
            m.particleFlags = m.particleFlags | PARTICLE_SPARKLES | PARTICLE_DUST
        end
    elseif particleTheme == 2 then
        if isBurst then
            m.particleFlags = m.particleFlags | PARTICLE_MIST_CIRCLE | PARTICLE_NOTE | PARTICLE_SPARKLES
        else
            m.particleFlags = m.particleFlags | PARTICLE_NOTE
        end
    elseif particleTheme == 3 then
        if isBurst then
            m.particleFlags = m.particleFlags | PARTICLE_MIST_CIRCLE | PARTICLE_SNOW | PARTICLE_BUBBLE
        else
            m.particleFlags = m.particleFlags | PARTICLE_SNOW | PARTICLE_BUBBLE
        end
    end
end

local function mario_update(m)
    if m.playerIndex ~= 0 then return end

    local activeToggle = buttonOptions[selectedBtnIndex].btn
    local activeLaunchToggle = launchBtnOptions[selectedLaunchBtnIndex].btn

    -- Separate button to toggle Launching ON/OFF anytime
    if (m.controller.buttonPressed & activeLaunchToggle) ~= 0 then
        launchEnabled = not launchEnabled
        if enableSounds then
            play_sound(SOUND_MENU_CHANGE_SELECT, m.marioObj.header.gfx.cameraToObject)
        end
        if launchEnabled then
            hud_print("Launch Mode: ON (Full BLJ Blast + Effects)")
        else
            hud_print("Launch Mode: OFF (Safe Cliff Pop + Spin)")
        end
    end

    -- D-Pad Down manually clears stored speed anytime
    if (m.controller.buttonPressed & D_JPAD) ~= 0 and storedSpeed < 0 then
        storedSpeed = 0
        if enableSounds then
            play_sound(SOUND_MENU_CAMERA_BUZZ, m.marioObj.header.gfx.cameraToObject)
        end
        hud_print("Speed Bank Cleared!")
    end

    -- Toggle Freeze / Launch
    if (m.controller.buttonPressed & activeToggle) ~= 0 then
        local onGround = (m.action & ACT_FLAG_STATIONARY) ~= 0 or m.pos.y <= m.floorHeight + 5.0
        local canCliffSave = cliffSaver and keepSpeed and (storedSpeed < 0)

        if frozen or onGround or canCliffSave then
            frozen = not frozen
            if frozen then
                freezeX = m.pos.x
                freezeZ = m.pos.z
                launching = false

                if not keepSpeed then
                    storedSpeed = 0
                end

                if enableSounds then
                    play_sound(SOUND_MENU_CLICK_FILE_SELECT, m.marioObj.header.gfx.cameraToObject)
                end

                if not onGround and canCliffSave then
                    hud_print("Cliff Saved! (Banked Speed: " .. math.floor(storedSpeed) .. ")")
                elseif storedSpeed < 0 then
                    hud_print("Frozen (Banked Speed: " .. math.floor(storedSpeed) .. ")")
                else
                    hud_print("Frozen!")
                end
            else
                -- Aim opposite the stick right before unfreezing
                local rawX = m.controller.stickX
                local rawY = m.controller.stickY
                if math.abs(rawX) > 0.1 or math.abs(rawY) > 0.1 then
                    local stickAngle = atan2(rawY, rawX)
                    m.faceAngle.y = m.area.camera.yaw + stickAngle
                end

                if storedSpeed < 0 then
                    if launchEnabled then
                        -- Full BLJ Launch
                        set_mario_action(m, ACT_LONG_JUMP, 0)
                        m.forwardVel = storedSpeed
                        m.vel.y = launchPop
                        launching = true

                        apply_particles(m, true)

                        if enableSounds then
                            play_sound(SOUND_GENERAL_CANNON_UP, m.marioObj.header.gfx.cameraToObject)
                        end

                        hud_print("BLJ LAUNCH! Speed: " .. math.floor(storedSpeed))
                    else
                        -- Cliff Pop with Spin enabled
                        set_mario_action(m, ACT_JUMP, 0)
                        m.forwardVel = 0
                        m.vel.y = launchPop
                        launching = true -- Setting this to true allows the spin check below to run on unfreeze!

                        hud_print("Cliff Pop! (Speed Saved: " .. math.floor(storedSpeed) .. ")")
                    end
                else
                    hud_print("Unfrozen!")
                end
            end
        elseif not onGround and cliffSaver then
            if not keepSpeed then
                hud_print("Cliff Saver disabled: Keep Speed Bank is OFF!")
            else
                hud_print("No banked speed for Cliff Saver!")
            end
        end
    end

    if frozen then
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
            local gain = hyperMode and (speedGain * 5) or speedGain
            storedSpeed = storedSpeed - gain
            hud_print("Stored BLJ Speed: " .. math.floor(storedSpeed))

            apply_particles(m, false)

            if enableSounds then
                play_sound(SOUND_GENERAL_COIN, m.marioObj.header.gfx.cameraToObject)
            end
        end

        if storedSpeed < 0 then
            apply_particles(m, false)
        end

        local rawX = m.controller.stickX
        local rawY = m.controller.stickY
        if math.abs(rawX) > 0.1 or math.abs(rawY) > 0.1 then
            local stickAngle = atan2(rawY, rawX)
            m.faceAngle.y = m.area.camera.yaw + stickAngle
        end

        m.forwardVel = 0
    elseif launching then
        -- Apply helicopter spin whenever launching/popping if the toggle is on
        if launchSpin then
            m.faceAngle.y = m.faceAngle.y + 0x1500
        end

        if not launchEnabled or math.abs(m.forwardVel) <= 40 then
            if m.pos.y <= m.floorHeight + 5.0 then
                launching = false
            end
        else
            apply_particles(m, false)
        end
    end
end

hook_event(HOOK_MARIO_UPDATE, mario_update)
