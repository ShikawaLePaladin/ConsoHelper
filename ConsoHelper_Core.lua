-- Conso Helper - Core
-- Settings, bag/aura scanning, icon resolution, weapon enchant handling, minimap button, slash commands.

ConsoHelper = {}
local CH = ConsoHelper

local ADDON_VERSION = "1.6.1"

-- ============================================================================
-- SETTINGS
-- ============================================================================

local function InitDefaults()
  if not ConsoHelper_Settings then ConsoHelper_Settings = {} end
  local S = ConsoHelper_Settings
  S.version = ADDON_VERSION
  if not S.enabledBuffs then S.enabledBuffs = {} end
  S.buffTracker = nil   -- old estimated timers: the real time left is now read from the game
  if not S.settings then S.settings = {} end

  local defaults = {
    scale = 1.0,
    updateInterval = 1,
    iconsPerRow = 10,
    iconSize = 26,
    iconSpacing = 4,
    pauseInCombat = false,
    hideFrameInCombat = false,
    showTooltips = true,
    hoverToShow = false,
    lockFrame = false,
    showBackground = true,
    showTitle = true,
    showTimer = true,
    warningMinutes = 5,
    raidOnly = false,
    showOnlyWhenLow = false,
    minimapAngle = 225,
    minimapHidden = false,
    shoppingThreshold = 1,
    framePosition = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", x = 0, y = 32 },
  }
  for k, v in pairs(defaults) do
    if S.settings[k] == nil then S.settings[k] = v end
  end
  -- 1.6.1: "Pause updates in combat" used to be on by default and froze the icons until the end
  -- of the fight. Turned off once for existing characters; it can be ticked again in the settings.
  if not S.settings.pauseFix then
    S.settings.pauseFix = true
    S.settings.pauseInCombat = false
  end
  -- never trust the saved combat state (logout or /reload during a fight left it stuck on)
  S.settings.inCombat = UnitAffectingCombat("player") and true or false
end

-- ============================================================================
-- HELPERS
-- ============================================================================

function CH.UniqueKey(entry)
  if entry.kind == "enchant" then
    return entry.name .. "_" .. entry.slot
  end
  return entry.name
end

function CH.IsEnabled(entry)
  return CH.enabledSet[CH.UniqueKey(entry)] == true
end

function CH.SetEnabled(entry, value)
  local key = CH.UniqueKey(entry)
  if value then
    CH.enabledSet[key] = true
  else
    CH.enabledSet[key] = nil
  end
end

function CH.RebuildEnabledSet()
  CH.enabledSet = {}
  for _, key in ipairs(ConsoHelper_Settings.enabledBuffs) do
    CH.enabledSet[key] = true
  end
end

function CH.SaveEnabledSet()
  local list = {}
  for _, entry in ipairs(ConsoHelper_Data.buffs) do
    local key = CH.UniqueKey(entry)
    if CH.enabledSet[key] then
      table.insert(list, key)
    end
  end
  ConsoHelper_Settings.enabledBuffs = list
end

function CH.FormatTime(seconds)
  if not seconds or seconds <= 0 then return "" end
  if seconds >= 3600 then
    return string.format("%dh", math.ceil(seconds / 3600))
  elseif seconds >= 60 then
    return string.format("%d:%02d", math.floor(seconds / 60), math.floor(math.mod(seconds, 60)))
  else
    return string.format("%ds", math.floor(seconds))
  end
end

-- ============================================================================
-- ITEM ICON RESOLUTION (dynamic via GetItemInfo, no hardcoded icon paths)
-- ============================================================================

CH.iconCache = {}
CH.pendingIcons = {}
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- GetItemInfo alone doesn't reliably make the client request uncached item data from
-- the server on this server - only actually rendering a tooltip for the item does
-- (which is why hovering an icon "fixes" it). This hidden tooltip mimics a hover for
-- every pending item so icons resolve on their own, without the player touching them.
local primeTip = CreateFrame("GameTooltip", "ConsoHelperPrimeTooltip", nil, "GameTooltipTemplate")
primeTip:SetOwner(UIParent, "ANCHOR_NONE")

function CH.ResolveIcon(entry)
  if entry.kind == "spell" then
    return entry.icon
  end

  local cached = CH.iconCache[entry.itemID]
  if cached then return cached end

  local _, _, _, _, _, _, _, _, texture = GetItemInfo(entry.itemID)
  if texture then
    CH.iconCache[entry.itemID] = texture
    CH.pendingIcons[entry.itemID] = nil
    return texture
  end

  CH.pendingIcons[entry.itemID] = true
  return FALLBACK_ICON
end

-- an item the server never answers for is asked again every second for 15 s, then every 15 s
local pendingTries = {}
local retryTick = 0

local function RetryPendingIcons()
  local resolvedAny = false
  retryTick = retryTick + 1
  for itemID in pairs(CH.pendingIcons) do
    pendingTries[itemID] = (pendingTries[itemID] or 0) + 1
  end
  for itemID in pairs(CH.pendingIcons) do
    local _, _, _, _, _, _, _, _, texture
    if pendingTries[itemID] <= 15 or math.mod(retryTick, 15) == 0 then
      _, _, _, _, _, _, _, _, texture = GetItemInfo(itemID)
    end
    if texture then
      CH.iconCache[itemID] = texture
      CH.pendingIcons[itemID] = nil
      resolvedAny = true
    elseif pendingTries[itemID] <= 15 or math.mod(retryTick, 15) == 0 then
      primeTip:SetHyperlink("item:" .. itemID)
    end
  end
  if resolvedAny and ConsoHelper_UI and ConsoHelper_UI.RefreshIcons then
    ConsoHelper_UI.RefreshIcons()
  end
end

-- ============================================================================
-- BAG SCANNING (keyed by itemID, parsed from item link - locale independent)
-- ============================================================================

CH.bagCache = {}
local bagCacheTime = 0

local function ParseItemID(itemLink)
  if not itemLink then return nil end
  local _, _, idString = string.find(itemLink, "item:(%d+)")
  if idString then return tonumber(idString) end
  return nil
end

function CH.ScanBags(force)
  local now = GetTime()
  if not force and (now - bagCacheTime) < 2 then return end

  local cache = {}
  for bag = 0, 4 do
    local slots = GetContainerNumSlots(bag)
    if slots and slots > 0 then
      for slot = 1, slots do
        local itemLink = GetContainerItemLink(bag, slot)
        if itemLink then
          local itemID = ParseItemID(itemLink)
          if itemID then
            local _, itemCount = GetContainerItemInfo(bag, slot)
            itemCount = itemCount or 0
            if itemCount < 0 then itemCount = math.abs(itemCount) end
            cache[itemID] = (cache[itemID] or 0) + itemCount
          end
        end
      end
    end
  end
  CH.bagCache = cache
  bagCacheTime = now
end

function CH.GetBagCount(entry)
  if not entry.itemID then return 0 end
  return CH.bagCache[entry.itemID] or 0
end

local function FindBagSlot(itemID)
  for bag = 0, 4 do
    local slots = GetContainerNumSlots(bag)
    if slots and slots > 0 then
      for slot = 1, slots do
        local itemLink = GetContainerItemLink(bag, slot)
        if itemLink and ParseItemID(itemLink) == itemID then
          return bag, slot
        end
      end
    end
  end
  return nil
end

function CH.UseItem(entry)
  local bag, slot = FindBagSlot(entry.itemID)
  if bag then
    UseContainerItem(bag, slot)
    return true
  end
  DEFAULT_CHAT_FRAME:AddMessage("|cffFF6B6BConso Helper:|r " .. entry.name .. " not found in bags.")
  return false
end

function CH.ApplyEnchant(entry)
  local bag, slot = FindBagSlot(entry.itemID)
  if not bag then
    DEFAULT_CHAT_FRAME:AddMessage("|cffFF6B6BConso Helper:|r " .. entry.name .. " not found in bags.")
    return false
  end

  local invSlot = (entry.slot == "mainhand") and 16 or 17
  local slotLabel = (entry.slot == "mainhand") and "MAIN HAND" or "OFF HAND"

  if not GetInventoryItemTexture("player", invSlot) then
    DEFAULT_CHAT_FRAME:AddMessage("|cffFF6B6BNo weapon equipped in " .. slotLabel .. " slot.|r")
    return false
  end

  UseContainerItem(bag, slot)

  -- the oil / stone now waits for a target. If it did not (casting, busy, cooldown...), clicking the
  -- weapon slot would PICK UP the weapon instead: never do that.
  if not (SpellIsTargeting and SpellIsTargeting()) then
    DEFAULT_CHAT_FRAME:AddMessage("|cffFF6B6BConso Helper:|r could not use " .. entry.name .. " right now (casting or busy?). Try again.")
    return false
  end
  PickupInventoryItem(invSlot)   -- same as clicking the weapon slot while the item waits for a target
  if SpellIsTargeting() then SpellStopTargeting() end

  DEFAULT_CHAT_FRAME:AddMessage("|cff00FF00" .. entry.name .. " applied to your " .. slotLabel .. " weapon.|r")
  return true
end

-- ============================================================================
-- WEAPON ENCHANT STATE
-- ============================================================================

function CH.HasWeaponEnchant(slot)
  local hasMainHand, _, _, hasOffHand = GetWeaponEnchantInfo()
  if slot == "mainhand" then return hasMainHand and true or false end
  if slot == "offhand" then return hasOffHand and true or false end
  return false
end

function CH.GetWeaponEnchantRemaining(slot)
  local hasMainHand, mainExpire, _, hasOffHand, offExpire = GetWeaponEnchantInfo()
  if slot == "mainhand" and hasMainHand and mainExpire then
    return mainExpire / 1000
  elseif slot == "offhand" and hasOffHand and offExpire then
    return offExpire / 1000
  end
  return nil
end

-- ============================================================================
-- BUFF/AURA TRACKING (names, icons and real time left, read from the game)
-- ============================================================================

-- Texture path casing returned by UnitBuff doesn't always match GetItemInfo's casing
-- for the same file, so everything is compared lower-cased.
-- Buff NAMES are also collected via a hidden scanning tooltip (SetPlayerBuff), because
-- for several consumables the aura texture differs per server while the aura name is
-- stable (e.g. Cerebral Cortex Compound -> "Infallible Mind").
-- Both tables: lower-cased key -> seconds left (0 = no time limit).
local activeAuraTextures = {}
local activeAuraNames = {}

local scanTip = CreateFrame("GameTooltip", "ConsoHelperScanTooltip", nil, "GameTooltipTemplate")
scanTip:SetOwner(UIParent, "ANCHOR_NONE")

local function Trim(s)
  if not s then return s end
  return string.gsub(s, "^%s*(.-)%s*$", "%1")
end

CH.lastAuraScan = {}   -- { index, texture, name, untilCancelled, left } in buff order

local function RebuildAuraTables()
  activeAuraTextures = {}
  activeAuraNames = {}
  for _, aura in ipairs(CH.lastAuraScan) do
    local key = string.lower(aura.texture)
    activeAuraTextures[key] = math.max(activeAuraTextures[key] or 0, aura.left)
    if aura.name and aura.name ~= "" then
      activeAuraNames[string.lower(aura.name)] = aura.left
    end
  end
end

-- full read: textures, names (hidden tooltip) and time left of every buff
local function FullAuraScan()
  CH.lastAuraScan = {}
  for i = 0, 31 do
    local index, untilCancelled = GetPlayerBuff(i, "HELPFUL")
    if not index or index < 0 then break end
    local texture = GetPlayerBuffTexture(index)
    if texture then
      local left = (untilCancelled ~= 1 and GetPlayerBuffTimeLeft(index)) or 0
      scanTip:ClearLines()
      scanTip:SetPlayerBuff(index)
      local nameLine = ConsoHelperScanTooltipTextLeft1
      local name = nameLine and Trim(nameLine:GetText())
      table.insert(CH.lastAuraScan, { index = index, texture = texture, name = name, untilCancelled = untilCancelled, left = left })
    end
  end
  RebuildAuraTables()
end

-- light read (every tick): only the time left, as long as the buffs are the same as at the last full read.
-- The names only change when the buffs change, so the tooltip is not read 32 times a second any more.
local function RefreshAuraTimes()
  local n = table.getn(CH.lastAuraScan)
  for i = 1, n do
    local aura = CH.lastAuraScan[i]
    local index = GetPlayerBuff(i - 1, "HELPFUL")
    if index ~= aura.index or GetPlayerBuffTexture(index) ~= aura.texture then
      return FullAuraScan()
    end
    aura.left = (aura.untilCancelled ~= 1 and GetPlayerBuffTimeLeft(index)) or 0
  end
  local extra = GetPlayerBuff(n, "HELPFUL")
  if n < 32 and extra and extra >= 0 then return FullAuraScan() end
  RebuildAuraTables()
end

local function RefreshActiveAuras(full)
  if full then FullAuraScan() else RefreshAuraTimes() end
end

-- Seconds left on the aura of this entry (0 = no time limit), or nil when it is not active.
local function FindAura(entry, resolvedIcon)
  local left = activeAuraNames[string.lower(entry.name)]
  if not left and entry.buffName then left = activeAuraNames[string.lower(entry.buffName)] end
  -- nameOnly: the icon of this buff is shared with other consumables (Dreamtonic / Spirit of Zanza) -> trust the aura NAME only
  if left or entry.nameOnly then return left end
  left = activeAuraTextures[string.lower(resolvedIcon)]
  if not left and entry.buffIcon then left = activeAuraTextures[string.lower(entry.buffIcon)] end
  if not left and entry.raidbuffIcon then left = activeAuraTextures[string.lower(entry.raidbuffIcon)] end
  return left
end

-- Returns: isActive (bool), remainingSeconds (number or nil)
function CH.GetBuffState(entry)
  if entry.kind == "enchant" then
    local active = CH.HasWeaponEnchant(entry.slot)
    return active, active and CH.GetWeaponEnchantRemaining(entry.slot) or nil
  end

  local left = FindAura(entry, CH.ResolveIcon(entry))
  if not left then return false, nil end
  -- class buffs (no duration in the database) never show a timer
  if entry.duration and entry.duration > 0 and left > 0 then return true, left end
  return true, nil
end

-- ============================================================================
-- UPDATE TICKER
-- ============================================================================

local tickerFrame = CreateFrame("Frame")
local elapsedAccum = 0
local pendingIconAccum = 0
local bagsDirty, aurasDirty = false, false   -- set by the events, handled once on the next frame
local fullScanAt = 0

tickerFrame:SetScript("OnUpdate", function()
  elapsedAccum = elapsedAccum + arg1
  pendingIconAccum = pendingIconAccum + arg1

  if pendingIconAccum >= 1 then
    pendingIconAccum = 0
    RetryPendingIcons()
  end

  local interval = ConsoHelper_Settings and ConsoHelper_Settings.settings.updateInterval or 1
  if elapsedAccum >= interval or bagsDirty or aurasDirty then
    elapsedAccum = 0
    if bagsDirty then CH.ScanBags(true) end
    local now = GetTime()
    local full = aurasDirty or now - fullScanAt >= 10   -- full read when the buffs changed, and every 10 s to be safe
    if full then fullScanAt = now end
    bagsDirty, aurasDirty = false, false
    RefreshActiveAuras(full)
    if ConsoHelper_UI and ConsoHelper_UI.UpdateStatus then
      ConsoHelper_UI.UpdateStatus()
    end
  end
end)

-- ============================================================================
-- EVENT-DRIVEN REFRESH (instant instead of waiting for the next poll tick)
-- ============================================================================

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("BAG_UPDATE")
eventFrame:RegisterEvent("UNIT_AURA")
eventFrame:RegisterEvent("PLAYER_AURAS_CHANGED")
eventFrame:SetScript("OnEvent", function()
  if event == "BAG_UPDATE" then
    bagsDirty = true
  elseif event == "PLAYER_AURAS_CHANGED" or arg1 == "player" then
    aurasDirty = true
  end
end)

-- ============================================================================
-- COMBAT / RAID STATE
-- ============================================================================

local combatFrame = CreateFrame("Frame")
combatFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
combatFrame:RegisterEvent("RAID_ROSTER_UPDATE")
combatFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
combatFrame:SetScript("OnEvent", function()
  if not ConsoHelper_Settings or not ConsoHelper_Settings.settings then return end
  if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
    ConsoHelper_Settings.settings.inCombat = (event == "PLAYER_REGEN_DISABLED")
  else
    ConsoHelper_Settings.settings.inRaid = GetNumRaidMembers() > 0
  end
  if ConsoHelper_UI and ConsoHelper_UI.UpdateFrameVisibility then
    ConsoHelper_UI.UpdateFrameVisibility()
  end
  aurasDirty = true   -- refresh on the next frame (end of a paused or hidden fight, zone change)
end)

-- ============================================================================
-- SLASH COMMANDS
-- ============================================================================

local function PrintDebug()
  DEFAULT_CHAT_FRAME:AddMessage("|cff00CCFFConso Helper debug - active auras:|r")
  if table.getn(CH.lastAuraScan) == 0 then
    DEFAULT_CHAT_FRAME:AddMessage("  (none)")
  end
  for i, aura in ipairs(CH.lastAuraScan) do
    DEFAULT_CHAT_FRAME:AddMessage("  " .. i .. ". |cffFFFF00" .. (aura.name or "?") .. "|r (" .. math.floor(aura.left or 0) .. "s) - " .. tostring(aura.texture))
  end

  DEFAULT_CHAT_FRAME:AddMessage("|cff00CCFFTracked consumables/enchants:|r")
  for _, entry in ipairs(ConsoHelper_Data.buffs) do
    if entry.kind ~= "spell" and CH.IsEnabled(entry) then
      local active = CH.GetBuffState(entry)
      local color = active and "|cff55ff55" or "|cffff5555"
      local icon = CH.ResolveIcon(entry)
      local extra = entry.buffName and (" buffName=" .. entry.buffName) or ""
      DEFAULT_CHAT_FRAME:AddMessage("  " .. color .. tostring(active) .. "|r " .. entry.name .. " (icon=" .. tostring(icon) .. extra .. ")")
    end
  end
end

SLASH_CONSOHELPER1 = "/conso"
SLASH_CONSOHELPER2 = "/ch"
SlashCmdList["CONSOHELPER"] = function(msg)
  msg = string.lower(msg or "")
  if msg == "config" or msg == "settings" then
    ConsoHelper_UI.ToggleSettings()
  elseif msg == "shop" or msg == "shopping" then
    ConsoHelper_UI.ToggleShoppingList()
  elseif msg == "reset" then
    ConsoHelper_UI.ToggleResetConfirm()
  elseif msg == "debug" then
    PrintDebug()
  elseif msg == "order" or msg == "arrange" then
    ConsoHelper_UI.ToggleArrange()
  elseif msg == "order reset" or msg == "arrange reset" then
    ConsoHelper_UI.ResetOrder()
  elseif msg == "minimap" then
    ConsoHelper_UI.ToggleMinimapButton()
  else
    ConsoHelper_UI.ToggleSelection()
  end
end

-- ============================================================================
-- INIT
-- ============================================================================

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("VARIABLES_LOADED")
initFrame:SetScript("OnEvent", function()
  InitDefaults()
  CH.RebuildEnabledSet()
  CH.ScanBags(true)
  RefreshActiveAuras(true)
  ConsoHelper_Settings.settings.inRaid = GetNumRaidMembers() > 0
  if ConsoHelper_UI and ConsoHelper_UI.OnReady then
    ConsoHelper_UI.OnReady()
  end
  DEFAULT_CHAT_FRAME:AddMessage("|cff00CCFFConso Helper|r loaded. Type |cffFFFF00/conso|r to select buffs, |cffFFFF00/conso config|r for settings.")
end)
