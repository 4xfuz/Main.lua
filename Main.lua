
local Rayfield= loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
getgenv().SecureMode = true

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local CoreGui
pcall(function()
 CoreGui = game:GetService("CoreGui")
end)

local atan2 = math.atan2 or function(y, x)
 return math.atan(y, x)
end

--==================== SETTINGS ====================--
local HitboxEnabled      = false
local HitboxTeamCheck    = false
local HitboxSize         = 20
local HitboxTransparency = 0.7

local EspEnabled    = false
local EspHighlights = false
local EspTracers    = false
local EspTeamCheck  = false

local TracerThickness = 2
local UseDrawingAPI   = false

local ActiveTracers = {}
local TracerGui     = nil
local OriginalData  = setmetatable({}, { __mode = "k" })

--==================== HELPERS ====================--
local function GetPlayerColor(player)
 if player and player.Team then
  return player.TeamColor.Color
 end
 return Color3.fromRGB(255, 255, 255)
end

local function IsSameTeam(player, localPlayer)
 return localPlayer.Team ~= nil and player.Team == localPlayer.Team
end

local function GetTargetPart(player)
 local character = player.Character
 if not character then return nil end

 local humanoid = character:FindFirstChildOfClass("Humanoid")
 if humanoid and humanoid.Health <= 0 then return nil end

 return character:FindFirstChild("HumanoidRootPart")
  or character.PrimaryPart
  or character:FindFirstChild("UpperTorso")
  or character:FindFirstChild("Torso")
  or character:FindFirstChild("Head")
end

--==================== HITBOX ====================--
local function ApplyHitbox(part)
 if not OriginalData[part] then
  OriginalData[part] = {
   Size         = part.Size,
   Transparency = part.Transparency,
   Color        = part.Color,
   Material     = part.Material,
   CanCollide   = part.CanCollide,
  }
 end

 part.Size         = Vector3.new(HitboxSize, HitboxSize, HitboxSize)
 part.Color        = Color3.fromRGB(101, 67, 33)
 part.Transparency = HitboxTransparency
 part.Material     = Enum.Material.SmoothPlastic
 part.CanCollide   = false
end

local function RestoreHitbox(part)
 local data = OriginalData[part]
 if not data then return end
 OriginalData[part] = nil

 pcall(function()
  part.Size         = data.Size
  part.Transparency = data.Transparency
  part.Color        = data.Color
  part.Material     = data.Material
  part.CanCollide   = data.CanCollide
 end)
end

--==================== HIGHLIGHTS ====================--
local function CreateHighlight(player)
 local character = player.Character
 if not character then return end

 local highlight = character:FindFirstChild("HubHighlight")
 if not highlight then
  highlight = Instance.new("Highlight")
  highlight.Name = "HubHighlight"
  highlight.FillTransparency = 0.5
  highlight.OutlineTransparency = 0
  highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
  highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
  highlight.Adornee = character
  highlight.Parent = character
 end

 highlight.FillColor = GetPlayerColor(player)
end

local function ClearHighlights()
 for _, player in ipairs(Players:GetPlayers()) do
  local character = player.Character
  if character then
   local highlight = character:FindFirstChild("HubHighlight")
   if highlight then
    pcall(function()
     highlight:Destroy()
    end)
   end
  end
 end
end

--==================== TRACER GUI ====================--
local function EnsureTracerGui()
 if TracerGui and TracerGui.Parent then
  TracerGui.Enabled = true
  return TracerGui
 end
 TracerGui = nil

 local localPlayer = Players.LocalPlayer
 if not localPlayer then return nil end

 local gui = Instance.new("ScreenGui")
 gui.Name          = "HubTracerLayer"
 gui.ResetOnSpawn  = false
 gui.IgnoreGuiInset = true
 gui.DisplayOrder  = 2147483647
 gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

 local attached = false

 if CoreGui then
  attached = pcall(function()
   gui.Parent = CoreGui
  end) and gui.Parent ~= nil end

 if not attached then local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
  if not playerGui then
   pcall(function()
    playerGui = localPlayer:WaitForChild("PlayerGui", 5)
   end)
  end
  if playerGui then
   attached = pcall(function()
    gui.Parent = playerGui
   end) and gui.Parent ~= nil
  end
 end

 if not attached then
  pcall(function()
   gui:Destroy()
  end)
  return nil
 end

 TracerGui = gui
 return gui
end

--==================== TRACER CREATE ====================--
local function CreateTracer(player)
 if UseDrawingAPI and Drawing and Drawing.new then
  local ok, tracer = pcall(function()
   local outline = Drawing.new("Line")
   outline.Thickness    = TracerThickness + 2
   outline.Color        = Color3.fromRGB(0, 0, 0)
   outline.Transparency = 0.45
   outline.Visible      = false

   local line = Drawing.new("Line")
   line.Thickness    = TracerThickness
   line.Color        = GetPlayerColor(player)
   line.Transparency = 1
   line.Visible      = false

   return { IsDrawing = true, Line = line, Outline = outline }
  end)

  if ok and tracer then
   return tracer
  end
 end

 local gui = EnsureTracerGui()
 if not gui then return nil end

 local outline = Instance.new("Frame")
 outline.Name                 = "TracerOutline_" .. player.Name
 outline.AnchorPoint          = Vector2.new(0.5, 0.5)
 outline.BackgroundColor3     = Color3.fromRGB(0, 0, 0)
 outline.BackgroundTransparency = 0.35
 outline.BorderSizePixel      = 0
 outline.Size                 = UDim2.fromOffset(0, TracerThickness + 2)
 outline.Position             = UDim2.fromOffset(0, 0)
 outline.ZIndex               = 1
 outline.Visible              = false
 outline.Parent               = gui

 local line = Instance.new("Frame")
 line.Name                 = "Tracer_" .. player.Name
 line.AnchorPoint          = Vector2.new(0.5, 0.5)
 line.BackgroundColor3     = GetPlayerColor(player)
 line.BackgroundTransparency = 0
 line.BorderSizePixel      = 0
 line.Size                 = UDim2.fromOffset(0, TracerThickness)
 line.Position             = UDim2.fromOffset(0, 0)
 line.ZIndex               = 2
 line.Visible              = false
 line.Parent               = gui

 return { IsDrawing = false, Line = line, Outline = outline }
end

--==================== TRACER UPDATE ====================--
local function HideTracer(tracer)
 if not tracer then return end

 if tracer.IsDrawing then
  pcall(function()
   tracer.Line.Visible = false
   tracer.Outline.Visible = false
  end)
  return
 end

 if tracer.Line then
  pcall(function()
   tracer.Line.Visible = false
  end)
 end
 if tracer.Outline then
  pcall(function()
   tracer.Outline.Visible = false
  end)
 end
end

local function UpdateTracer(tracer, fromX, fromY, toX, toY, color)
 if not tracer then return end

 if tracer.IsDrawing then
  local fromPoint = Vector2.new(fromX, fromY)
  local toPoint   = Vector2.new(toX, toY)

  pcall(function()
   tracer.Outline.From    = fromPoint
   tracer.Outline.To      = toPoint
   tracer.Outline.Visible = true
  end)

  pcall(function()
   tracer.Line.From    = fromPoint
   tracer.Line.To      = toPoint
   tracer.Line.Color   = color
   tracer.Line.Visible = true
  end)
  return
 end

 local line    = tracer.Line
 local outline = tracer.Outline

 if not line or not line.Parent then
  HideTracer(tracer)
  return
 end

 local dx = toX - fromX
 local dy = toY - fromY
 local length = math.sqrt(dx * dx + dy * dy)

 if length < 1 then
  HideTracer(tracer)
  return
 end

 local rotation = math.deg(atan2(dy, dx))
 local midX = (fromX + toX) * 0.5
 local midY = (fromY + toY) * 0.5

 line.BackgroundColor3 = color
 line.Position         = UDim2.fromOffset(midX, midY)
 line.Size             = UDim2.fromOffset(length, TracerThickness)
 line.Rotation         = rotation
 line.Visible          = true

 if outline and outline.Parent then
  outline.Position = UDim2.fromOffset(midX, midY)
  outline.Size     = UDim2.fromOffset(length, TracerThickness + 2)
  outline.Rotation = rotation
  outline.Visible  = true
 end
end

local function RemoveTracer(player) local tracer = ActiveTracers[player] ActiveTracers[player] = nil

 if not tracer then return end

 if tracer.IsDrawing then
  pcall(function()
   if tracer.Line then tracer.Line:Remove() end
  end)
  pcall(function()
   if tracer.Outline then tracer.Outline:Remove() end
  end)
  return
 end

 if tracer.Line then
  pcall(function()
   tracer.Line.Visible = false
   tracer.Line:Destroy()
  end)
 end
 if tracer.Outline then
  pcall(function()
   tracer.Outline.Visible = false
   tracer.Outline:Destroy()
  end)
 end
end

local function ClearTracers()
 local list = {}
 for player in pairs(ActiveTracers) do
  table.insert(list, player)
 end
 for _, player in ipairs(list) do
  RemoveTracer(player)
 end
end

--==================== MAIN LOOP ====================--
RunService.RenderStepped:Connect(function()
 local localPlayer = Players.LocalPlayer
 local camera = workspace.CurrentCamera

 if not localPlayer or not camera then
  return
 end

 local viewport = camera.ViewportSize
 local originX = viewport.X * 0.5
 local originY = viewport.Y

 local tracersOn = EspTracers and EspEnabled

 for _, player in ipairs(Players:GetPlayers()) do
  if player ~= localPlayer then
   local ok = pcall(function()
    local character = player.Character
    local part = GetTargetPart(player)
    local sameTeam = IsSameTeam(player, localPlayer)

    -- Hitbox
    if part then
     if HitboxEnabled and not (HitboxTeamCheck and sameTeam) then
      ApplyHitbox(part)
     else
      RestoreHitbox(part)
     end
    elseif character then
     local rootPart = character:FindFirstChild("HumanoidRootPart")
     if rootPart then
      RestoreHitbox(rootPart)
     end
    end

    -- Highlight
    if character then
     if EspEnabled and EspHighlights and not (EspTeamCheck and sameTeam) then
      CreateHighlight(player)
     else
      local highlight = character:FindFirstChild("HubHighlight")
      if highlight then
       highlight:Destroy()
      end
     end
    end

    -- Tracers
    if tracersOn and part and not (EspTeamCheck and sameTeam) then
     local tracer = ActiveTracers[player]
     if not tracer then
      tracer = CreateTracer(player)
      ActiveTracers[player] = tracer
     end

     if tracer then
      local screenPos = camera:WorldToViewportPoint(part.Position)

      if screenPos.Z > 0 then
       UpdateTracer(
        tracer,
        originX,
        originY,
        screenPos.X,
        screenPos.Y,
        GetPlayerColor(player)
       )
      else
       HideTracer(tracer)
      end
     end
    else
     RemoveTracer(player)
    end
   end)
  end
 end

 -- Cleanup players that left
 for player in pairs(ActiveTracers) do
  if not Players:FindFirstChild(player.Name) then
   RemoveTracer(player)
  end
 end
end)

--==================== UI ====================--
local Window = Rayfield:CreateWindow({
 Name = "Universal Hub | Developer: 4xfuz",
 LoadingTitle = "Universal Hub",
 LoadingSubtitle = "by 4xfuz",
 ConfigurationSaving = { Enabled = false },
 Discord = { Enabled = false },
 KeySystem = false,
})

local Tab1 = Window:CreateTab("Hitbox Engine")
local Tab2 = Window:CreateTab("ESP Settings")
local Tab3 = Window:CreateTab("Settings")

local MasterToggle, HighlightsToggle, TracersToggle

--// ===== HITBOX ===== //
Tab1:CreateToggle({
 Name = "Hit Box Toggle",
 CurrentValue = false,
 Callback = function(Value)
  HitboxEnabled = Value
 end,
})

Tab1:CreateToggle({
 Name = "Hitbox Team Check",
 CurrentValue = false,
 Callback = function(Value)
  HitboxTeamCheck = Value
 end,
})

Tab1:CreateSlider({
 Name = "Hit Box Size",
 Range = { 0, 50 },
 Increment = 0.7,
 CurrentValue = 20,
 Callback = function(Value)
  HitboxSize = Value
 end,
})

Tab1:CreateSlider({
 Name = "Transparency",
 Range = { 0, 1 },
 Increment = 0.1,
 CurrentValue = 0.7,
 Callback = function(Value)
  HitboxTransparency = Value
 end,
})

--// ===== ESP ===== //
MasterToggle = Tab2:CreateToggle({
 Name = "ESP Master Toggle",
 CurrentValue = false,
 Callback = function(Value)
  EspEnabled = Value
  if not Value then
   EspHighlights = false
   EspTracers = false
   ClearHighlights()
   ClearTracers() pcall(function() HighlightsToggle:Set(false) end)
   pcall(function() TracersToggle:Set(false) end)
  end
 end,
})

Tab2:CreateToggle({
 Name = "ESP Team Check",
 CurrentValue = false,
 Callback = function(Value)
  EspTeamCheck = Value
 end,
})

HighlightsToggle = Tab2:CreateToggle({
 Name = "Team Colored Highlights",
 CurrentValue = false,
 Callback = function(Value)
  EspHighlights = Value
  if Value then
   EspEnabled = true
   pcall(function() MasterToggle:Set(true) end)
  end
 end,
})

TracersToggle = Tab2:CreateToggle({
 Name = "Team Colored Tracers",
 CurrentValue = false,
 Callback = function(Value)
  EspTracers = Value
  if Value then
   EspEnabled = true
   pcall(function() MasterToggle:Set(true) end)
  else
   ClearTracers()
  end
 end,
})

Tab2:CreateSlider({
 Name = "Tracer Thickness",
 Range = { 1, 10 },
 Increment = 1,
 CurrentValue = 2,
 Callback = function(Value)
  TracerThickness = Value
 end,
})

Tab2:CreateToggle({
 Name = "Use Drawing API (lighter)",
 CurrentValue = false,
 Callback = function(Value)
  ClearTracers()
  UseDrawingAPI = Value
 end,
})

--// ===== SETTINGS ===== //
Tab3:CreateParagraph({ Title = "Developer", Content = "4xfuz" })
Tab3:CreateParagraph({ Title = "Discord Username", Content = "wxcr15" })
