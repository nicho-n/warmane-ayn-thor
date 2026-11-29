-- WarriorSwing (bundled with Warmane DS): a warrior's swing timer, where the cast bar is, in
-- combat, with a blinking "NOT ATTACKING" warning while auto attack is off. On by default;
-- /swing off and /swing on switch it for this character (WarriorSwingChar, saved per character).

local function isWarrior()
    local _, class = UnitClass("player")
    return class == "WARRIOR"
end
local function enabled()
    return isWarrior() and not (type(WarriorSwingChar) == "table" and WarriorSwingChar.off)
end

---------------------------------------------------------------------------
-- Swing timer: a bar where the cast bar is, shown only in combat (warriors). It fills over
-- your main hand's swing time and starts again on each swing (a white hit or miss, Heroic
-- Strike or Cleave, which replace the swing, and Slam, which restarts it). Parrying an attack
-- speeds up your next swing as WoW does (40% of the swing time, down to 20% left), and haste
-- changes mid-swing stretch or shrink what's left. With two weapons only the main hand is
-- timed (3.3.5 doesn't say which hand swung, so swings well before the main hand's are skipped).
---------------------------------------------------------------------------
local HEROIC_STRIKE = GetSpellInfo(78) or "Heroic Strike"
local CLEAVE = GetSpellInfo(845) or "Cleave"
local SLAM = GetSpellInfo(1464) or "Slam"

local swing = CreateFrame("StatusBar", "WarriorSwingBar", UIParent)
swing:SetWidth(195) swing:SetHeight(11)
swing:SetFrameStrata("HIGH")
swing:SetStatusBarTexture([[Interface\TargetingFrame\UI-StatusBar]])
swing:SetStatusBarColor(0.95, 0.72, 0.18)
swing:SetMinMaxValues(0, 1)
swing:SetValue(0)
swing.bg = swing:CreateTexture(nil, "BACKGROUND")
swing.bg:SetPoint("TOPLEFT", -1, 1) swing.bg:SetPoint("BOTTOMRIGHT", 1, -1)
swing.bg:SetTexture(0, 0, 0, 0.7)
swing.spark = swing:CreateTexture(nil, "OVERLAY")
swing.spark:SetTexture([[Interface\CastingBar\UI-CastingBar-Spark]])
swing.spark:SetBlendMode("ADD")
swing.spark:SetWidth(20) swing.spark:SetHeight(26)
swing.text = swing:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
swing.text:SetPoint("RIGHT", swing, "RIGHT", -3, 0)
swing:Hide()

-- "NOT ATTACKING" above the bar, blinking, while auto attack is off in combat.
-- PLAYER_ENTER_COMBAT / PLAYER_LEAVE_COMBAT are auto attack turning on and off.
local AUTO_ATTACK = GetSpellInfo(6603) or "Attack"
local autoAttacking = false
-- A gold box (gold border, gold background, gold glow around it, like a proc), red text.
swing.warn = CreateFrame("Frame", nil, swing)
swing.warn:SetPoint("BOTTOM", swing, "TOP", 0, 10)
swing.warn:SetHeight(26)
swing.warn:SetBackdrop({
    bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
    edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
swing.warn:SetBackdropColor(1, 0.82, 0.2, 0.95)
swing.warn:SetBackdropBorderColor(1, 0.82, 0.2)
swing.warn.glow = swing.warn:CreateTexture(nil, "BACKGROUND")
swing.warn.glow:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
swing.warn.glow:SetBlendMode("ADD")
swing.warn.glow:SetVertexColor(1, 0.82, 0.2)
swing.warn.glow:SetTexCoord(0.2, 0.8, 0.2, 0.8)
swing.warn.glow:SetPoint("TOPLEFT", -10, 10)
swing.warn.glow:SetPoint("BOTTOMRIGHT", 10, -10)
swing.warn.text = swing.warn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
swing.warn.text:SetPoint("CENTER", 0, 0)
swing.warn.text:SetTextColor(1, 0.3, 0.25) -- the nameplates' red, a little whiter
swing.warn.text:SetShadowColor(0, 0, 0, 0) -- no dark shadow on the gold
do -- a thin dark outline keeps the bright red readable on the gold
    local font, size = swing.warn.text:GetFont()
    if font then swing.warn.text:SetFont(font, size, "OUTLINE") end
end
swing.warn.text:SetText("NOT ATTACKING")
swing.warn:SetWidth(math.max(170, swing.warn.text:GetStringWidth() + 24))
swing.warn:Hide()

local swingStart, swingEnd, swingSpeed = 0, 0, 0
local castShown -- where the bar is: on the cast bar's spot, or above it while casting

local function placeSwing()
    local cast = CastingBarFrame
    local casting = cast and cast:IsShown() or false
    if casting == castShown then return end
    castShown = casting
    swing:ClearAllPoints()
    if not cast then swing:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 180)
    elseif casting then swing:SetPoint("BOTTOM", cast, "TOP", 0, 14)
    else swing:SetPoint("CENTER", cast, "CENTER", 0, 0) end
end

local function startSwing()
    local speed = UnitAttackSpeed("player")
    if not speed or speed <= 0 then return end
    swingSpeed, swingStart = speed, GetTime()
    swingEnd = swingStart + speed
end

local function showSwing()
    if not enabled() then return end
    castShown = nil
    placeSwing()
    swing:Show()
end

swing:SetScript("OnUpdate", function(self)
    placeSwing()
    if autoAttacking or IsCurrentSpell(AUTO_ATTACK) then
        self.warn:Hide()
    else
        self.warn:Show()
        self.warn:SetAlpha((math.floor(GetTime() * 3) % 2 == 0) and 1 or 0.15)
    end
    local now = GetTime()
    local value, left = 1, 0
    if swingEnd > now and swingEnd > swingStart then
        value = (now - swingStart) / (swingEnd - swingStart)
        left = swingEnd - now
    end
    self:SetValue(value)
    self.spark:SetPoint("CENTER", self, "LEFT", self:GetWidth() * value, 0)
    self.text:SetText(left > 0 and string.format("%.1f", left) or "")
end)

local swingEvents = CreateFrame("Frame")
swingEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
swingEvents:RegisterEvent("PLAYER_ENTER_COMBAT")
swingEvents:RegisterEvent("PLAYER_LEAVE_COMBAT")
swingEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
swingEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
swingEvents:RegisterEvent("UNIT_ATTACK_SPEED")
swingEvents:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
swingEvents:SetScript("OnEvent", function(_, ev, arg1, event, sourceGUID, _, _, destGUID, _, _, ...)
    if ev == "PLAYER_REGEN_DISABLED" then showSwing() return end
    if ev == "PLAYER_ENTER_COMBAT" then autoAttacking = true return end
    if ev == "PLAYER_LEAVE_COMBAT" then autoAttacking = false return end
    if ev == "PLAYER_REGEN_ENABLED" then swing:Hide() swingEnd = 0 return end
    if ev == "PLAYER_ENTERING_WORLD" then
        if UnitAffectingCombat("player") then showSwing() else swing:Hide() end
        return
    end
    if ev == "UNIT_ATTACK_SPEED" then
        -- Haste changed mid-swing: what's left of it scales with the new speed.
        if arg1 ~= "player" then return end
        local speed = UnitAttackSpeed("player")
        local now = GetTime()
        if speed and speed > 0 and swingSpeed > 0 and swingEnd > now then
            local left = (swingEnd - now) * speed / swingSpeed
            swingEnd = now + left
            swingStart = swingEnd - speed
        end
        if speed and speed > 0 then swingSpeed = speed end
        return
    end
    local me = UnitGUID("player")
    if sourceGUID == me then
        if event == "SWING_DAMAGE" or event == "SWING_MISSED" then
            local _, offSpeed = UnitAttackSpeed("player")
            -- Two weapons: an off hand swing comes well before the main hand's is due.
            if offSpeed and swingEnd > 0 and GetTime() < swingEnd - 0.2 * swingSpeed then return end
            startSwing()
        elseif event == "SPELL_DAMAGE" or event == "SPELL_MISSED" then
            local _, spellName = ...
            if spellName == HEROIC_STRIKE or spellName == CLEAVE then startSwing() end
        elseif event == "SPELL_CAST_SUCCESS" then
            local _, spellName = ...
            if spellName == SLAM then startSwing() end
        end
    elseif destGUID == me then
        -- Parry haste: you parried, so your next swing comes sooner.
        local missType
        if event == "SWING_MISSED" then missType = ...
        elseif event == "SPELL_MISSED" then missType = select(4, ...) end
        if missType == "PARRY" and swingSpeed > 0 then
            local now = GetTime()
            local left = swingEnd - now
            if left > 0.6 * swingSpeed then swingEnd = swingEnd - 0.4 * swingSpeed
            elseif left > 0.2 * swingSpeed then swingEnd = now + 0.2 * swingSpeed end
        end
    end
end)

-- /swing on, /swing off.
SLASH_WARRIORSWING1 = "/swing"
SlashCmdList.WARRIORSWING = function(msg)
    msg = (msg or ""):lower()
    local say = function(text) DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99WarriorSwing|r: " .. text) end
    if not isWarrior() then say("for warriors only.") return end
    if msg:find("^%s*off") then
        WarriorSwingChar = { off = true }
        swing:Hide()
        say("off. /swing on turns it back on.")
    elseif msg:find("^%s*on") then
        WarriorSwingChar = nil
        if UnitAffectingCombat("player") then showSwing() end
        say("on.")
    else
        say((enabled() and "on" or "off") .. ". /swing on, /swing off.")
    end
end
