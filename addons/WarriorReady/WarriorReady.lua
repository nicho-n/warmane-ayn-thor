-- WarriorReady (bundled with Warmane DS): for warriors, and only once the player turns it on
-- (a popup on each warrior's first login; /wr on, /wr off later). Saved per character.
--  - Procs and other abilities light up on the action bars when they're ready, in any stance.
--    On ConsolePort's bar, the L2 / R2 / L2+R2 actions show beside their button (procs bigger,
--    blinking), and stance macros aren't greyed out when only the stance is wrong.
--  - The same action bar in every stance: ConsolePort's bar stays on the main page, and on
--    turning on, what's on the stance pages moves onto the main page's empty buttons.
--  - The current stance in the bottom left corner.
-- (The swing timer is its own addon, WarriorSwing.)
--
-- WoW only calls the procs usable in the right stance, so it watches what makes them ready
-- itself:
--   Revenge:      you block, dodge or parry; ready for 5 seconds (no countdown shown: its
--                 window can't be followed exactly outside Defensive Stance).
--   Overpower:    your target dodges your attack; ready for 5 seconds.
--   Battle Shout: while you don't have it (or Blessing of Might, which it doesn't stack with),
--                 in combat or with the rage for it; no countdown.
--   Demoralizing Shout: in combat, while your target (alive, hostile, within 10 yards) doesn't
--                 have it or an effect it doesn't stack with; no countdown.
--   Victory Rush: after a kill (WoW's "<Victory Rush>" alert); ready for 20 seconds.
-- Works on WoW's default action bars and on ConsolePort's bar.
-- A button lights up (gold pulsing border, icon not greyed out) when it is the spell or a macro
-- that casts it, the window is open, the spell is off cooldown and you have the rage. On
-- ConsolePort's bar a modifier button (L2 / R2 / both) shows its slice beside the main button
-- while ready, tinted pulsing gold, the same place its cooldowns show.

local WINDOW = 5      -- seconds Revenge / Overpower stay ready after their trigger

local REVENGE = GetSpellInfo(6572) or "Revenge"
local OVERPOWER = GetSpellInfo(7384) or "Overpower"
local VICTORY_RUSH = GetSpellInfo(34428) or "Victory Rush"
local VICTORIOUS = GetSpellInfo(32216) or "Victorious"
local BATTLE_SHOUT = GetSpellInfo(6673) or "Battle Shout"
local MIGHT = GetSpellInfo(19740) or "Blessing of Might"
local GREATER_MIGHT = GetSpellInfo(25782) or "Greater Blessing of Might"
local DEMO_SHOUT = GetSpellInfo(1160) or "Demoralizing Shout"
-- Attack power reductions that don't stack with Demoralizing Shout.
local DEMO_LIKE = {}
for _, id in ipairs({ 1160, 99, 702, 26017 }) do -- Demo Shout, Demo Roar, Curse of Weakness, Vindication
    local name = GetSpellInfo(id)
    if name then DEMO_LIKE[#DEMO_LIKE + 1] = name end
end
local readyUntil = { [REVENGE] = 0, [OVERPOWER] = 0, [VICTORY_RUSH] = 0, [BATTLE_SHOUT] = 0, [DEMO_SHOUT] = 0 }
local RAGE = { [REVENGE] = 5, [OVERPOWER] = 5, [VICTORY_RUSH] = 0, [BATTLE_SHOUT] = 10, [DEMO_SHOUT] = 10 }

local BARS = { "ActionButton", "BonusActionButton", "MultiBarBottomLeftButton",
    "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton" }

-- ConsolePort's bar buttons (filled in by scanConsolePort).
local cpButtons = {}
local stancePagingOff = false -- set once stance paging is turned off on ConsolePort's bar

-- On or off for this character: WarriorReadyChar is saved per character ({ active = true or
-- false, merged = true once the stance pages were moved }); nil until the player answers.
local function isWarrior()
    local _, class = UnitClass("player")
    return class == "WARRIOR"
end
local function active()
    return type(WarriorReadyChar) == "table" and WarriorReadyChar.active == true and isWarrior()
end
local finishActivation -- below: sets everything up once turned on

local function playerGUID() return UnitGUID("player") end

-- Which of the spells an action slot casts (the spell itself, or a macro with it).
local function actionSpell(slot)
    if not slot or not HasAction(slot) then return nil end
    local kind, id, _, spellId = GetActionInfo(slot)
    if kind == "spell" then
        -- WoW versions differ in what id is (a spellbook slot or the spell's id): try each.
        for _, name in ipairs({ spellId and GetSpellInfo(spellId) or false,
                id and GetSpellName(id, BOOKTYPE_SPELL) or false, id and GetSpellInfo(id) or false }) do
            if name and readyUntil[name] then return name end
        end
    elseif kind == "macro" and id then
        local body = GetMacroBody(id) or ""
        for line in body:gmatch("[^\n]+") do
            local lower = line:lower()
            if lower:find("^%s*/cast") or lower:find("^%s*#show") then
                for spell in pairs(readyUntil) do
                    if line:find(spell, 1, true) then return spell end
                end
            end
        end
    end
    return nil
end

-- The stances each proc can be used in. In one of them WoW knows whether the proc is really
-- up, so its answer wins there; in the others, the tracking above has to do.
local function stanceSet(...)
    local set = {}
    for i = 1, select("#", ...) do
        local name = GetSpellInfo((select(i, ...)))
        if name then set[name] = true end
    end
    return set
end
local PROC_STANCES = {
    [REVENGE] = stanceSet(71), -- Defensive
    [OVERPOWER] = stanceSet(2457), -- Battle
    [VICTORY_RUSH] = stanceSet(2457, 2458), -- Battle, Berserker
}
local function currentStance()
    local form = GetShapeshiftForm()
    if not form or form == 0 then return nil end
    local _, name = GetShapeshiftFormInfo(form)
    return name
end

local function isReady(spell)
    if spell == BATTLE_SHOUT then
        -- Not a proc: lit while the buff is missing. Out of combat only with the rage for it,
        -- so it doesn't glow all the time in town (in combat, Bloodrage can give the rage).
        if not GetSpellInfo(BATTLE_SHOUT) then return false end -- not learned
        if UnitBuff("player", BATTLE_SHOUT) or UnitBuff("player", MIGHT) or UnitBuff("player", GREATER_MIGHT) then return false end
        local start, duration = GetSpellCooldown(BATTLE_SHOUT)
        if start and start > 0 and duration and duration > 1.6 then return false end
        return UnitAffectingCombat("player") or UnitPower("player", 1) >= RAGE[spell]
    end
    if spell == DEMO_SHOUT then
        -- Not a proc: lit in combat while the target is missing it.
        if not GetSpellInfo(DEMO_SHOUT) or not UnitAffectingCombat("player") then return false end
        if not (UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")) then return false end
        if not CheckInteractDistance("target", 3) then return false end -- the shout reaches 10 yards
        for _, name in ipairs(DEMO_LIKE) do
            if UnitDebuff("target", name) then return false end
        end
        local start, duration = GetSpellCooldown(DEMO_SHOUT)
        if start and start > 0 and duration and duration > 1.6 then return false end
        return UnitPower("player", 1) >= RAGE[spell]
    end
    if GetTime() >= readyUntil[spell] then return false end
    local stanceName = currentStance()
    if stanceName and PROC_STANCES[spell][stanceName] then
        local usable, noRage = IsUsableSpell(spell)
        if not usable and not noRage then return false end -- WoW says the proc isn't up
    end
    local start, duration = GetSpellCooldown(spell)
    if start and start > 0 and duration and duration > 1.6 then return false end -- not just the GCD
    return UnitPower("player", 1) >= RAGE[spell]
end

-- Stance macros (e.g. "/cast Battle Stance" then "/cast Charge"): WoW greys them out in the
-- wrong stance. The spell they end on is shown as usable when it would work after the swap.
local STANCES = {}
for _, id in ipairs({ 2457, 71, 2458 }) do -- Battle, Defensive, Berserker Stance
    local name = GetSpellInfo(id)
    if name then STANCES[name] = true end
end
local CHARGE = GetSpellInfo(100) or "Charge"

-- "/cast [nostance:1] Battle Stance" -> "Battle Stance"; "/cast !Overpower(Rank 1)" -> "Overpower".
local function castName(line)
    local rest = line:match("^%s*/cast%s+(.+)$") or line:match("^%s*/use%s+(.+)$")
    if not rest then return nil end
    rest = rest:gsub("%[.-%]", ""):gsub("^%s*!", ""):gsub("%(.-%)", "")
    rest = rest:match("^%s*(.-)%s*$")
    if rest == "" then return nil end
    return rest
end

local macroCache = {} -- macro body -> spell it ends on (false: not a stance macro)
local function stanceMacroSpell(slot)
    if not slot or not HasAction(slot) then return nil end
    local kind, id = GetActionInfo(slot)
    if kind ~= "macro" or not id then return nil end
    local body = GetMacroBody(id) or ""
    local cached = macroCache[body]
    if cached == nil then
        local hasStance, last = false, nil
        for line in body:gmatch("[^\n]+") do
            if line:lower():find("^%s*/cast") then
                local name = castName(line)
                if name and STANCES[name] then hasStance = true
                elseif name then last = name end
            end
        end
        cached = (hasStance and last) or false
        macroCache[body] = cached
    end
    return cached or nil
end

-- Would the spell work if the stance were right?
local function usableIgnoringStance(spell)
    if readyUntil[spell] then return isReady(spell) end
    if not GetSpellInfo(spell) then return false end -- not known
    local start, duration = GetSpellCooldown(spell)
    if start and start > 0 and duration and duration > 1.6 then return false end
    local _, _, _, cost, _, powerType = GetSpellInfo(spell)
    if powerType == 1 and cost and UnitPower("player", 1) < cost then return false end
    if spell == CHARGE and UnitAffectingCombat("player") then return false end
    if IsHarmfulSpell(spell) then
        if not (UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")) then return false end
        if IsSpellInRange(spell, "target") == 0 then return false end
    end
    return true
end

-- Victory Rush: its Victorious aura is hidden on 3.3.5 (UnitBuff doesn't list it), so the
-- window comes from WoW's reactive-ability alert (see COMBAT_TEXT_UPDATE below). If a server
-- does show the buff, its end time is used.
local VICTORY_WINDOW = 20
local function updateVictorious()
    local name, _, _, _, _, _, expires = UnitBuff("player", VICTORIOUS)
    if name and expires and expires > 0 then readyUntil[VICTORY_RUSH] = expires end
end

-- The glow: WoW's action button border, added in gold, pulsing.
local glows = {}
-- Blinks about twice a second: fully on, then dimmed.
local function blinkAlpha() return (math.floor(GetTime() * 4) % 2 == 0) and 1 or 0.3 end
local hideGlow -- below glowFor
local procTime
-- Seconds left on a proc, as shown on the buttons.
procTime = function(spell)
    if spell == REVENGE or spell == BATTLE_SHOUT or spell == DEMO_SHOUT then return "" end -- lights up, but no countdown
    local left = readyUntil[spell] - GetTime()
    return left > 0 and tostring(math.ceil(left)) or ""
end

local function glowFor(button)
    local g = glows[button]
    if g then return g end
    g = button:CreateTexture(nil, "OVERLAY")
    g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    g:SetBlendMode("ADD")
    g:SetVertexColor(1, 0.82, 0.2)
    g:SetWidth(button:GetWidth() * 1.75)
    g:SetHeight(button:GetHeight() * 1.75)
    g:SetPoint("CENTER", button, "CENTER", 0, 0)
    g:Hide()
    -- Seconds left on the proc, at the top of the button.
    g.timer = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    g.timer:SetPoint("TOP", button, "TOP", 0, -2)
    g.timer:SetTextColor(1, 0.82, 0.2)
    g.timer:Hide()
    glows[button] = g
    return g
end
hideGlow = function(button)
    local g = glows[button]
    if g then g:Hide() g.timer:Hide() end
end

-- ConsolePort modifier buttons sit behind the main button and only show a slice of their icon
-- (built from strips in button._sliceMaskContainer). A gold layer over each strip tints it.
local sliceGlows = {}
local function hideSliceGlow(button)
    local list = sliceGlows[button]
    if list then for _, t in ipairs(list) do t:Hide() end end
end
local function showSliceGlow(button, pulse)
    local c = button._sliceMaskContainer
    if not c or not c._sliceTextures then return false end
    local list = sliceGlows[button]
    if list and list.container ~= c then hideSliceGlow(button) list = nil end -- rebuilt
    if not list then
        list = { container = c }
        for _, tex in pairs(c._sliceTextures) do
            local g = tex:GetParent():CreateTexture(nil, "OVERLAY")
            g:SetAllPoints(tex)
            g:SetTexture(1, 0.82, 0.2)
            g:SetBlendMode("ADD")
            list[#list + 1] = g
        end
        sliceGlows[button] = list
    end
    for _, t in ipairs(list) do t:SetAlpha(0.6 * pulse) t:Show() end
    return true
end

local function isModifierButton(button)
    return cpButtons[button] and button.mod and button.mod ~= "" and not button.isMainButton
end

local shown = {} -- modifier buttons this addon faded in

-- Shown as usable by this addon: a proc that's ready, or a stance macro that would work.
local function overrideUsable(slot)
    local spell = actionSpell(slot)
    if spell and isReady(spell) then return true end
    local sm = stanceMacroSpell(slot)
    return sm and usableIgnoringStance(sm) or false
end

-- ConsolePort recolours its icons only on WoW's usable events; when this addon's answer
-- changes, recolour the same way it does (through the button's IsUsable, overridden below).
local cpUsable, blizzUsable = {}, {}
local function cpRecolor(b)
    if b.outOfRange or not b.icon or not b.IsUsable then return end
    local isUsable, noMana = b:IsUsable()
    local colors = b.config and b.config.colors
    if isUsable then
        b.icon:SetVertexColor(1, 1, 1)
    elseif noMana and colors and colors.mana then
        b.icon:SetVertexColor(unpack(colors.mana))
    else
        b.icon:SetVertexColor(0.4, 0.4, 0.4)
    end
end
local function updateButton(button, pulse, slot)
    if not button then return end
    local modifier = isModifierButton(button)
    if not modifier and not button:IsVisible() then
        hideGlow(button)
        return
    end
    local spell = actionSpell(slot or button.action)
    local ready = spell and isReady(spell)
    if modifier then
        -- Modifier buttons stay hidden behind the main button: their procs show as small icons
        -- beside it instead (updateProcLabels). Undo what earlier versions did to them.
        if shown[button] then shown[button] = nil button:SetGlowing(false) end
        hideSliceGlow(button)
        hideGlow(button)
        return
    end
    if ready then
        local g = glowFor(button)
        g:SetAlpha(pulse)
        g:Show()
        g.timer:SetText(procTime(spell))
        g.timer:Show()
    else
        hideGlow(button)
    end
    -- Not greyed out while ready, or while a stance macro's spell would work after the swap.
    local usable = ready or overrideUsable(slot or button.action)
    if cpButtons[button] then
        if usable ~= (cpUsable[button] or false) then
            cpUsable[button] = usable
            cpRecolor(button)
        end
    elseif usable then
        blizzUsable[button] = true
        local icon = button.icon or _G[button:GetName() .. "Icon"]
        if icon then icon:SetVertexColor(1, 1, 1) end
    elseif blizzUsable[button] then
        blizzUsable[button] = nil -- cleared first: the call below runs this again through the hook
        ActionButton_UpdateUsable(button) -- back to WoW's own colour
    end
end

-- ConsolePort's bar (the Thor): its buttons are named CPB_..., keep their action slot in
-- _state_action and grey the icon out through their own IsUsable, which is overridden here
-- so they show as usable while ready (no flicker against ConsolePort's own updates).
local function cpSlot(button)
    return button._state_type == "action" and tonumber(button._state_action) or nil
end
local function scanConsolePort()
    local f = EnumerateFrames()
    while f do
        local name = f.GetName and f:GetName()
        if name and name:find("^CPB_") and f.icon and f.IsUsable and not cpButtons[f] then
            cpButtons[f] = true
            f.IsUsable = function(self)
                if active() and overrideUsable(cpSlot(self)) then return true end
                -- Otherwise the button's own check, for whatever kind of action it holds now.
                local mt = getmetatable(self)
                local index = mt and mt.__index
                local own = type(index) == "table" and index.IsUsable
                if own then return own(self) end
                return true
            end
        end
        f = EnumerateFrames(f)
    end
end

local function forEachButton(fn)
    for _, bar in ipairs(BARS) do
        for i = 1, 12 do
            local b = _G[bar .. i]
            if b then fn(b, b.action) end
        end
    end
    for b in pairs(cpButtons) do fn(b, cpSlot(b)) end
end

-- /wr merge: moves what's on the stance pages (Battle 73-84, Defensive 85-96, Berserker
-- 97-108) onto the main page (1-12), into empty slots only; anything that doesn't fit is
-- listed and left where it is.
local function actionName(slot)
    local kind, id, _, spellId = GetActionInfo(slot)
    if kind == "spell" then return (spellId and GetSpellInfo(spellId)) or (id and GetSpellName(id, BOOKTYPE_SPELL)) or "spell" end
    if kind == "macro" then return (GetMacroInfo(id)) or "macro" end
    if kind == "item" then return (GetItemInfo(id)) or "item" end
    return kind or "?"
end
local STANCE_PAGES = { { 72, "Battle" }, { 84, "Defensive" }, { 96, "Berserker" } }
local function mergeStancePages()
    local out = DEFAULT_CHAT_FRAME
    if InCombatLockdown() then out:AddMessage("|cff33ff99WarriorReady|r: leave combat first.") return end
    local moved, left = 0, {}
    for i = 1, 12 do
        for _, page in ipairs(STANCE_PAGES) do
            local src = page[1] + i
            if HasAction(src) then
                if not HasAction(i) then
                    PickupAction(src) PlaceAction(i) ClearCursor()
                    moved = moved + 1
                elseif actionName(src) ~= actionName(i) then
                    left[#left + 1] = string.format("%s (%s page, button %d; main page has %s)", actionName(src), page[2], i, actionName(i))
                end
            end
        end
    end
    out:AddMessage(string.format("|cff33ff99WarriorReady|r: moved %d to the main page.", moved))
    for _, line in ipairs(left) do out:AddMessage("  not moved: " .. line) end
end

-- ConsolePort's bar: a proc on a button's L2 / R2 / L2+R2 action shows as a small icon beside
-- the button with a pulsing gold glow, where ThorControls shows those actions' cooldowns (a
-- ready proc is off cooldown, so the two never share the spot). Not while that trigger is
-- held: the button itself shows the action then, and glows.
-- Any other action that costs rage shows there too (no glow, no countdown) while you have
-- the rage for it and it's off cooldown, e.g. Heroic Strike on R2+Y.
local function rageReady(slot)
    if not slot or not HasAction(slot) then return false end
    local viaStance = stanceMacroSpell(slot)
    local spell = viaStance
    if not spell then
        local kind, id, _, spellId = GetActionInfo(slot)
        if kind == "spell" then
            spell = (spellId and GetSpellInfo(spellId)) or (id and GetSpellName(id, BOOKTYPE_SPELL))
        elseif kind == "macro" and id then
            spell = GetMacroSpell(id)
        end
    end
    if not spell then return false end
    local _, _, _, cost, _, powerType = GetSpellInfo(spell)
    if powerType ~= 1 or not cost or cost <= 0 then return false end -- not a rage ability
    if UnitPower("player", 1) < cost then return false end
    local start, duration = GetSpellCooldown(spell)
    if start and start > 0 and duration and duration > 1.6 then return false end -- not just the GCD
    -- WoW's other rules (Execute's health limit, the right stance...), except for stance
    -- macros, which change stance themselves.
    if not viaStance and not IsUsableAction(slot) then return false end
    return true
end
local PROC_MODS = { "SHIFT-", "CTRL-", "CTRL-SHIFT-" }
local PROC_ANCHOR = { -- {icon point, button point} by the button's orientation, as ThorControls
    ["SHIFT-"] = { down = { "TOPRIGHT", "BOTTOMLEFT" }, up = { "BOTTOMRIGHT", "TOPLEFT" },
        left = { "BOTTOMRIGHT", "TOPLEFT" }, right = { "BOTTOMLEFT", "TOPRIGHT" } },
    ["CTRL-"] = { down = { "TOPLEFT", "BOTTOMRIGHT" }, up = { "BOTTOMLEFT", "TOPRIGHT" },
        left = { "TOPRIGHT", "BOTTOMLEFT" }, right = { "TOPLEFT", "BOTTOMRIGHT" } },
    ["CTRL-SHIFT-"] = { down = { "TOP", "BOTTOM" }, up = { "BOTTOM", "TOP" },
        left = { "RIGHT", "LEFT" }, right = { "LEFT", "RIGHT" } },
}
local PROC_SIZE = 24      -- a ready ability with no proc
local PROC_BIG = 30       -- a proc: bigger, and it blinks
local procLabels = {}
local function procLabel(main, mod)
    local key = main:GetName() .. mod
    local f = procLabels[key]
    if f then return f end
    f = CreateFrame("Frame", nil, UIParent)
    f:SetWidth(PROC_SIZE) f:SetHeight(PROC_SIZE)
    f:SetFrameStrata("HIGH")
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.glow = f:CreateTexture(nil, "OVERLAY")
    f.glow:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
    f.glow:SetBlendMode("ADD")
    f.glow:SetVertexColor(1, 0.82, 0.2)
    f.glow:SetWidth(PROC_SIZE * 1.9) f.glow:SetHeight(PROC_SIZE * 1.9)
    f.glow:SetPoint("CENTER")
    f.timer = f:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    f.timer:SetPoint("CENTER", 0, 0)
    f.timer:SetTextColor(1, 0.82, 0.2)
    f:Hide()
    procLabels[key] = f
    return f
end
local function updateProcLabels(pulse)
    for b in pairs(cpButtons) do
        if b.isMainButton and (b.mod or "") == "" and b.GetAction then
            local visible = b:IsVisible()
            local state = b:GetAttribute("state")
            for _, mod in ipairs(PROC_MODS) do
                local show = false
                if visible and state ~= mod then
                    local kind, action = b:GetAction(mod)
                    local slot = kind == "action" and tonumber(action)
                    local spell = slot and actionSpell(slot)
                    local proc = spell and isReady(spell)
                    if proc or (slot and not spell and rageReady(slot)) then
                        local f = procLabel(b, mod)
                        -- Centred on the button's own L2 / R2 / L2+R2 section (ConsolePort's
                        -- hidden modifier button), so it always touches its own button; corner
                        -- anchors put it next to the neighbouring button's spots.
                        local wing = _G[b:GetName() .. "_" .. mod:sub(1, -2)]
                        local a = wing or PROC_ANCHOR[mod][b.orientation or "down"] or PROC_ANCHOR[mod].down
                        if f.anchor ~= a or f.main ~= b then
                            f.anchor, f.main = a, b
                            f:ClearAllPoints()
                            if wing then f:SetPoint("CENTER", wing, "CENTER", 0, 0)
                            else f:SetPoint(a[1], b, a[2], 0, 0) end
                        end
                        f.icon:SetTexture(GetActionTexture(tonumber(action)))
                        local size = proc and PROC_BIG or PROC_SIZE
                        if f.size ~= size then
                            f.size = size
                            f:SetWidth(size) f:SetHeight(size)
                            f.glow:SetWidth(size * 1.9) f.glow:SetHeight(size * 1.9)
                        end
                        if proc then
                            f.glow:SetAlpha(1) f.glow:Show()
                            f:SetAlpha(blinkAlpha())
                            f.timer:SetText(procTime(spell))
                        else
                            f.glow:Hide()
                            f:SetAlpha(1)
                            f.timer:SetText("")
                        end
                        f:Show()
                        show = true
                    end
                end
                if not show then
                    local f = procLabels[b:GetName() .. mod]
                    if f then f:Hide() end
                end
            end
        end
    end
end

-- Blizzard greys the icon out again whenever it updates usability: undo that while ready.
hooksecurefunc("ActionButton_UpdateUsable", function(button) if active() then updateButton(button, 1) end end)

local frame = CreateFrame("Frame")
local elapsedTotal = 0
frame:SetScript("OnUpdate", function(_, elapsed)
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal < 0.05 then return end
    if not active() then elapsedTotal = 0 return end
    local t = GetTime()
    local pulse = 0.55 + 0.45 * math.abs(math.sin(t * 3))
    elapsedTotal = 0
    forEachButton(function(b, slot) updateButton(b, pulse, slot) end)
    updateProcLabels(pulse)
end)

-- ConsolePort's bar: the same buttons in every stance. WoW gives each warrior stance its own
-- page of the main action bar (slots 73+); ConsolePortBar follows it. Warriors stay on the
-- normal page instead (vehicles still get their own bar). Needs to be out of combat.
-- (stancePagingOff is declared at the top)
local function disableStancePaging()
    if not active() or stancePagingOff or InCombatLockdown() then return end
    local bar = ConsolePortBar
    if not bar or not bar.GetAttribute or not bar:GetAttribute("UpdateActionBar") then return end
    stancePagingOff = true
    bar:SetAttribute("UpdateActionBar", [[
        if GetBonusBarOffset() == 5 then
            newstate = 11
        else
            newstate = GetActionBarPage()
        end
        self:SetAttribute('actionpage', newstate)
        control:ChildUpdate('actionpage', newstate)
    ]])
    bar:Execute([[ control:RunAttribute('UpdateActionBar') ]])
    -- ConsolePort's own pager (the raid cursor, utility ring and other secure helpers).
    if ConsolePort and ConsolePort.LoadActionPager then
        ConsolePort:LoadActionPager(nil, [[
            if HasVehicleActionBar and HasVehicleActionBar() then
                newstate = GetVehicleBarIndex()
            elseif GetBonusBarOffset() == 5 then
                newstate = 11
            else
                newstate = GetActionBarPage()
            end
        ]])
    end
end

-- ConsolePort's spell placer (pick a spell, press a button) and its button icons work out the
-- slot from the stance page too: in a stance it placed spells on the Battle Stance page, which
-- the bar no longer shows. For warriors they use the main page as well (vehicles unchanged).
local placementPatched = false
local function inVehicle()
    return (HasVehicleActionBar and HasVehicleActionBar()) or GetBonusBarOffset() == 5
end
local function patchConsolePortPlacement()
    if not active() or placementPatched or not ConsolePort or not ConsolePort.GetActionPage then return end
    placementPatched = true
    local origPage, origBonus = ConsolePort.GetActionPage, ConsolePort.GetBonusActionID
    ConsolePort.GetActionPage = function(self, ...)
        if inVehicle() then return origPage(self, ...) end
        return GetActionBarPage()
    end
    ConsolePort.GetBonusActionID = function(self, bindName, ...)
        if inVehicle() or not origBonus then return origBonus and origBonus(self, bindName, ...) end
        return self:GetActionID(bindName)
    end
end

-- Stance indicator: the current stance's icon and name in the bottom left corner.
local stance = CreateFrame("Frame", "WarriorReadyStance", UIParent)
stance:SetWidth(140) stance:SetHeight(28)
stance:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 8, 8)
stance:SetFrameStrata("LOW")
stance.icon = stance:CreateTexture(nil, "ARTWORK")
stance.icon:SetWidth(24) stance.icon:SetHeight(24)
stance.icon:SetPoint("LEFT", 0, 0)
stance.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
stance.text = stance:CreateFontString(nil, "OVERLAY", "GameFontNormal")
stance.text:SetPoint("LEFT", stance.icon, "RIGHT", 5, 0)
stance:Hide()
local function updateStance()
    local form = GetShapeshiftForm()
    if not active() or not form or form == 0 then stance:Hide() return end
    local texture, name = GetShapeshiftFormInfo(form)
    stance.icon:SetTexture(texture)
    stance.text:SetText(name or "")
    stance:Show()
end

frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
frame:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("UNIT_AURA")
frame:RegisterEvent("COMBAT_TEXT_UPDATE")
frame:RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN")
frame:RegisterEvent("CHAT_MSG_COMBAT_HONOR_GAIN")
frame:SetScript("OnEvent", function(_, ev, arg1, event, sourceGUID, _, _, destGUID, _, _, ...)
    -- WoW's own "<Revenge>" / "<Overpower>" / "<Victory Rush>" alert: the ability just became
    -- usable (event here is the spell's name).
    -- A kill that gives experience or honor gives Victorious. WoW's alert (below) only comes
    -- in a stance Victory Rush can be used in, so a kill in Defensive Stance needs this.
    if ev == "CHAT_MSG_COMBAT_XP_GAIN" or ev == "CHAT_MSG_COMBAT_HONOR_GAIN" then
        readyUntil[VICTORY_RUSH] = GetTime() + VICTORY_WINDOW
        return
    end
    if ev == "COMBAT_TEXT_UPDATE" then
        if arg1 == "SPELL_ACTIVE" and readyUntil[event] then
            readyUntil[event] = GetTime() + (event == VICTORY_RUSH and VICTORY_WINDOW or WINDOW)
        end
        return
    end
    if ev == "PLAYER_ENTERING_WORLD" then
        scanConsolePort() updateVictorious() finishActivation()
        return
    end
    if ev == "PLAYER_REGEN_ENABLED" then disableStancePaging() finishActivation() return end
    if ev == "UPDATE_SHAPESHIFT_FORM" or ev == "UPDATE_SHAPESHIFT_FORMS" then updateStance() return end
    if ev == "UNIT_AURA" then if arg1 == "player" then updateVictorious() end return end
    local me = playerGUID()
    if destGUID == me then
        -- Revenge: you blocked (fully or partly), dodged or parried.
        local missType, blocked
        if event == "SWING_MISSED" then
            missType = ...
        elseif event == "SPELL_MISSED" or event == "RANGE_MISSED" then
            missType = select(4, ...)
        elseif event == "SWING_DAMAGE" then
            blocked = select(5, ...)
        elseif event == "SPELL_DAMAGE" or event == "RANGE_DAMAGE" then
            blocked = select(8, ...)
        end
        if missType == "BLOCK" or missType == "DODGE" or missType == "PARRY" or (blocked and blocked > 0) then
            readyUntil[REVENGE] = GetTime() + WINDOW
        end
    elseif sourceGUID == me then
        -- Overpower: your target dodged.
        local missType
        if event == "SWING_MISSED" then missType = ...
        elseif event == "SPELL_MISSED" then missType = select(4, ...) end
        if missType == "DODGE" then readyUntil[OVERPOWER] = GetTime() + WINDOW end
        -- Used: the window closes.
        if event == "SPELL_CAST_SUCCESS" then
            local spellName = select(2, ...)
            if readyUntil[spellName] then readyUntil[spellName] = 0 end
        end
    end
end)

-- Turning on: everything above starts working, and (once per character) what's on the stance
-- pages moves onto the main page. Out of combat only (action bars can't change in combat);
-- in combat it finishes when combat ends.
local function say(text) DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99WarriorReady|r: " .. text) end
finishActivation = function()
    if not active() or InCombatLockdown() then return end
    scanConsolePort() disableStancePaging() patchConsolePortPlacement() updateStance()
    if not WarriorReadyChar.merged then
        WarriorReadyChar.merged = true
        mergeStancePages()
    end
end
local function activate()
    WarriorReadyChar = WarriorReadyChar or {}
    WarriorReadyChar.active = true
    if InCombatLockdown() then say("on. It finishes setting up when combat ends.") else say("on.") end
    finishActivation()
end
local function deactivate()
    WarriorReadyChar = WarriorReadyChar or {}
    WarriorReadyChar.active = false
    say("off. /reload to put the action bar back to WoW's stance pages. /wr on turns it back on.")
end

StaticPopupDialogs["WARRIORREADY_ACTIVATE"] = {
    text = "Activate WarriorReady? This will show procs on ConsolePort, merge the action bars across stances, and other recommended fixes.",
    button1 = "Activate",
    button2 = "No thanks",
    OnAccept = function() activate() end,
    OnCancel = function(_, _, reason)
        if reason == "clicked" then
            WarriorReadyChar = { active = false }
            say("off. Type /wr on any time to turn it on.")
        end
    end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

-- A warrior who hasn't answered yet gets asked once per login, a few seconds in (after the
-- loading screen and the other addons' messages).
local asker = CreateFrame("Frame")
asker:RegisterEvent("PLAYER_ENTERING_WORLD")
asker:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    if not isWarrior() or WarriorReadyChar ~= nil then return end
    local wait = 3
    self:SetScript("OnUpdate", function(_, elapsed)
        wait = wait - elapsed
        if wait > 0 then return end
        self:SetScript("OnUpdate", nil)
        if WarriorReadyChar == nil then StaticPopup_Show("WARRIORREADY_ACTIVATE") end
    end)
end)

-- /wr on, /wr off, /wr merge (moves the stance pages onto the main page again).
SLASH_WARRIORREADY1 = "/wr"
SlashCmdList.WARRIORREADY = function(msg)
    msg = (msg or ""):lower()
    if not isWarrior() then say("for warriors only.") return end
    if msg:find("^%s*on") then activate() return end
    if msg:find("^%s*off") then deactivate() return end
    if msg:find("merge") then mergeStancePages() return end
    say((active() and "on" or "off") .. ". /wr on, /wr off, /wr merge (stance pages onto the main page).")
end
