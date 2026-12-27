local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local UIS = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local me = Players.LocalPlayer

if CoreGui:FindFirstChild("ThreeSHubAllInOne") then
    CoreGui.ThreeSHubAllInOne:Destroy()
end

-- Единое глобальное хранилище состояний (защита от лимита локальных переменных)
local App = {
    Target = me,
    SpoofOwned = true,
    FaceOffsetZ = -0.10,
    Equipped = {},      -- [userId] = {Headless = bool, Korblox = bool, Assets = {[id]=true}}
    SpoofDB = {},       -- [origUserId] = {Player, OrigName, OrigDisplay, OrigId, NewName, NewDisplay, NewId}
    Badges = {},        -- [userId] = "Plus" | "Verified" | nil
    HeadNames = {},     -- [userId] = string
    Morphed = {},       -- [userId] = skinUserId
    ModelCache = {},
    PriceCache = setmetatable({}, {__mode = "k"}),
    Outfits = {
        {Name = "Sigma Blackvalk", Items = {134082579, 139607718, 124730194}},
        {Name = "Frigidus Flex", Items = {134082579, 139607718, 48545806, 74891470}},
        {Name = "Astra + Horns", Items = {134082579, 139607718, 162067148, 215718515}}
    },
    Catalog = {
        {Name = "Headless Horseman", Id = 134082579, Type = "Headless", PreviewId = 15093053680},
        {Name = "Korblox Deathspeaker", Id = 139607718, Type = "Korblox", PreviewId = 139607718},
        {Name = "Dominus Frigidus", Id = 48545806, Type = "Asset"},
        {Name = "Dominus Astra", Id = 162067148, Type = "Asset"},
        {Name = "Dominus Empyreus", Id = 21070012, Type = "Asset"},
        {Name = "Dominus Aureus", Id = 138932314, Type = "Asset"},
        {Name = "Dominus Infernus", Id = 31101391, Type = "Asset"},
        {Name = "Blackvalk", Id = 124730194, Type = "Asset"},
        {Name = "Valkyrie Helm", Id = 1365767, Type = "Asset"},
        {Name = "Sparkle Time Fedora", Id = 1285307, Type = "Asset"},
        {Name = "Midnight Blue Sparkle", Id = 119916949, Type = "Asset"},
        {Name = "Purple Sparkle Time", Id = 63043890, Type = "Asset"},
        {Name = "Orange Sparkle Time", Id = 215751161, Type = "Asset"},
        {Name = "Red Sparkle Time", Id = 72082328, Type = "Asset"},
        {Name = "Fiery Horns", Id = 215718515, Type = "Asset"},
        {Name = "Frozen Horns", Id = 74891470, Type = "Asset"},
        {Name = "Clockwork's Shades", Id = 11748356, Type = "Asset"},
        {Name = "The Void Star", Id = 1125510, Type = "Asset"},
        {Name = "Black Iron King", Id = 439945661, Type = "Asset"},
        {Name = "Classic Fedora", Id = 1029025, Type = "Asset"}
    },
    FallbackPrices = {
        ["красные светящиеся глаза"] = "6,666,666",
        ["red glowing eyes"] = "6,666,666",
        ["красная мельница"] = "15,000,000",
        ["red valkyrie"] = "15,000,000",
        ["огненные рога"] = "2,523,982",
        ["fiery horns"] = "2,523,982"
    },
    UI = {}
}

function App.RegisterPlayer(p)
    if not App.SpoofDB[p.UserId] then
        App.SpoofDB[p.UserId] = {
            Player = p,
            OrigName = p.Name,
            OrigDisplay = p.DisplayName,
            OrigId = p.UserId,
            NewName = p.Name,
            NewDisplay = p.DisplayName,
            NewId = p.UserId
        }
    end
    if not App.Equipped[p.UserId] then
        App.Equipped[p.UserId] = {Headless = false, Korblox = false, Assets = {}}
    end
end

for _, p in ipairs(Players:GetPlayers()) do App.RegisterPlayer(p) end
Players.PlayerAdded:Connect(App.RegisterPlayer)

-- ==================== ФУНКЦИИ КАТАЛОГА ====================
function App.FetchModel(assetId)
    if App.ModelCache[assetId] then return App.ModelCache[assetId]:Clone() end
    local ok, objs = pcall(function() return game:GetObjects("rbxassetid://" .. tostring(assetId)) end)
    if ok and objs and objs[1] then
        App.ModelCache[assetId] = objs[1]
        return objs[1]:Clone()
    end
    return nil
end

function App.ApplyHeadless(char, state)
    local head = char and char:FindFirstChild("Head")
    if not head then return end
    head.Transparency = state and 1 or 0
    for _, v in ipairs(head:GetChildren()) do
        if v:IsA("Decal") then v.Transparency = state and 1 or 0 end
    end
end

function App.ApplyKorblox(char, state)
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum and hum.RigType == Enum.HumanoidRigType.R15 then
        local rU = char:FindFirstChild("RightUpperLeg")
        local rL = char:FindFirstChild("RightLowerLeg")
        local rF = char:FindFirstChild("RightFoot")
        if state then
            if rU then
                rU.MeshId = "rbxassetid://902942096"
                rU.TextureID = "rbxassetid://902843398"
                rU.Color = Color3.new(1, 1, 1)
            end
            if rL then rL.Transparency = 1 end
            if rF then rF.Transparency = 1 end
        else
            if rL then rL.Transparency = 0 end
            if rF then rF.Transparency = 0 end
        end
    else
        local rLeg = char:FindFirstChild("Right Leg")
        if rLeg then
            for _, v in ipairs(char:GetChildren()) do
                if v:IsA("CharacterMesh") and v.BodyPart == Enum.BodyPart.RightLeg then v:Destroy() end
            end
            for _, v in ipairs(rLeg:GetChildren()) do
                if v:IsA("SpecialMesh") then v:Destroy() end
            end
            if state then
                local m = Instance.new("SpecialMesh")
                m.MeshType = Enum.MeshType.FileMesh
                m.MeshId = "rbxassetid://101851696"
                m.TextureId = "rbxassetid://101851254"
                m.Parent = rLeg
            end
        end
    end
end

function App.EquipAsset(char, assetId, state)
    if not char or not char:FindFirstChild("Head") then return end
    local tag = "Larp_Item_" .. tostring(assetId)
    local old = char:FindFirstChild(tag)
    if old then
        if not state then old:Destroy() end
        return
    end
    if not state then return end

    local item = App.FetchModel(assetId)
    if item then
        item.Name = tag
        local handle = item:FindFirstChild("Handle") or item:FindFirstChildWhichIsA("BasePart", true)
        if handle then
            handle.CanCollide = false
            handle.Massless = true
            handle.Anchored = false
            local att = handle:FindFirstChildOfClass("Attachment")
            local targetPart = char:FindFirstChild("Head")
            local targetAtt = att and targetPart:FindFirstChild(att.Name)
            if att and not targetAtt then
                for _, bp in ipairs(char:GetChildren()) do
                    if bp:IsA("BasePart") and bp:FindFirstChild(att.Name) then
                        targetPart = bp
                        targetAtt = bp:FindFirstChild(att.Name)
                        break
                    end
                end
            end
            local w = Instance.new("Weld")
            w.Part0 = targetPart
            w.Part1 = handle
            if att and targetAtt then
                w.C0 = targetAtt.CFrame * att.CFrame:Inverse()
            elseif item:IsA("Accoutrement") then
                w.C0 = CFrame.new(0, 0.5, 0) * item.AttachmentPoint:Inverse()
            else
                w.C0 = CFrame.new(0, 0.5, 0)
            end
            w.Parent = handle
            item.Parent = char
        end
    end
end

function App.SyncCatalog(plr)
    local char = plr and plr.Character
    if not char then return end
    App.RegisterPlayer(plr)
    local st = App.Equipped[plr.UserId]
    App.ApplyHeadless(char, st.Headless)
    App.ApplyKorblox(char, st.Korblox)
    for id, active in pairs(st.Assets) do
        if active then App.EquipAsset(char, id, true) end
    end
end
-- ==================== ФУНКЦИИ МОРФЕРА ====================
function App.ApplyFaceOffset(char)
    if not char then return end
    for _, acc in ipairs(char:GetChildren()) do
        if acc:IsA("Accessory") then
            local handle = acc:FindFirstChild("Handle")
            local weld = handle and handle:FindFirstChild("AccessoryWeld")
            local att = handle and handle:FindFirstChildOfClass("Attachment")
            local isFace = (att and att.Name:find("Face", 1, true)) or acc.AccessoryType == Enum.AccessoryType.Face or acc.Name:lower():find("mask")
            if weld and isFace then
                if not weld:GetAttribute("BaseC0") then
                    weld:SetAttribute("BaseC0", weld.C0)
                end
                weld.C0 = weld:GetAttribute("BaseC0") * CFrame.new(0, 0, App.FaceOffsetZ)
            end
        end
    end
end

function App.MorphCharacter(char, skinUserId)
    if not char or not skinUserId then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local ok, desc = pcall(function() return Players:GetHumanoidDescriptionFromUserId(skinUserId) end)
    if not ok or not desc then return end

    local okModel, refModel = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, hum.RigType) end)
    if not okModel or not refModel then return end

    for _, v in ipairs(char:GetChildren()) do
        if v:IsA("Accessory") or v:IsA("Shirt") or v:IsA("Pants") or v:IsA("ShirtGraphic") or v:IsA("CharacterMesh") or v:IsA("BodyColors") then
            v:Destroy()
        end
    end

    for _, v in ipairs(refModel:GetChildren()) do
        if v:IsA("BodyColors") or v:IsA("Shirt") or v:IsA("Pants") or v:IsA("ShirtGraphic") or v:IsA("CharacterMesh") then
            v:Clone().Parent = char
        end
    end

    for _, part in ipairs(char:GetChildren()) do
        if part:IsA("BasePart") then
            local refPart = refModel:FindFirstChild(part.Name)
            if refPart and refPart:IsA("BasePart") then
                if part:IsA("MeshPart") and refPart:IsA("MeshPart") then
                    pcall(function() part:ApplyMesh(refPart) end)
                end
                part.Size = refPart.Size
                part.Color = refPart.Color
                part.Transparency = refPart.Transparency

                for _, refChild in ipairs(refPart:GetChildren()) do
                    if refChild:IsA("Attachment") then
                        local existingAtt = part:FindFirstChild(refChild.Name)
                        if existingAtt and existingAtt:IsA("Attachment") then
                            existingAtt.CFrame = refChild.CFrame
                        else
                            refChild:Clone().Parent = part
                        end
                    end
                end
            end
        end
    end

    if hum.RigType == Enum.HumanoidRigType.R15 then
        pcall(function() hum:BuildRigFromAttachments() end)
    end

    local head = char:FindFirstChild("Head")
    local refHead = refModel:FindFirstChild("Head")
    if head and refHead then
        for _, c in ipairs(head:GetChildren()) do
            if c:IsA("Decal") or c:IsA("SurfaceAppearance") or c:IsA("Texture") then c:Destroy() end
        end
        for _, c in ipairs(refHead:GetChildren()) do
            if c:IsA("Decal") or c:IsA("SurfaceAppearance") or c:IsA("Texture") then c:Clone().Parent = head end
        end
    end

    for _, acc in ipairs(refModel:GetChildren()) do
        if acc:IsA("Accessory") then
            local cloneAcc = acc:Clone()
            local handle = cloneAcc:FindFirstChild("Handle") or cloneAcc:FindFirstChildWhichIsA("BasePart", true)
            if handle then
                handle.CanCollide = false
                handle.Massless = true
                handle.Anchored = false
                for _, w in ipairs(handle:GetChildren()) do
                    if w:IsA("Weld") or w:IsA("WeldConstraint") then w:Destroy() end
                end
            end
            cloneAcc.Parent = char
            if handle then
                local att = handle:FindFirstChildOfClass("Attachment")
                local targetPart = head
                local targetAtt = att and head and head:FindFirstChild(att.Name)
                if att and not targetAtt then
                    for _, bp in ipairs(char:GetChildren()) do
                        if bp:IsA("BasePart") and bp:FindFirstChild(att.Name) then
                            targetPart = bp
                            targetAtt = bp:FindFirstChild(att.Name)
                            break
                        end
                    end
                end
                if targetPart then
                    local weld = Instance.new("Weld")
                    weld.Name = "AccessoryWeld"
                    weld.Part0 = targetPart
                    weld.Part1 = handle
                    local baseC0 = (att and targetAtt) and (targetAtt.CFrame * att.CFrame:Inverse()) or CFrame.new(0, 0.5, 0)
                    weld:SetAttribute("BaseC0", baseC0)
                    weld.C0 = baseC0
                    weld.Parent = handle
                end
            end
        end
    end

    refModel:Destroy()
    App.ApplyFaceOffset(char)
end

local function hookPlayer(p)
    p.CharacterAdded:Connect(function(char)
        char:WaitForChild("Humanoid", 5)
        char:WaitForChild("Head", 5)
        task.wait(0.45)
        if App.Morphed[p.UserId] then
            App.MorphCharacter(char, App.Morphed[p.UserId])
        end
        App.SyncCatalog(p)
    end)
end

for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
Players.PlayerAdded:Connect(hookPlayer)
-- ==================== ХЕЛПЕРЫ ДЛЯ OWNED И ЗНАЧКОВ ====================
local BUILDER_REG = Font.new(
    "rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json",
    Enum.FontWeight.Regular,
    Enum.FontStyle.Normal
)
local BUILDER_BOLD = Font.new(
    "rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json",
    Enum.FontWeight.Bold,
    Enum.FontStyle.Normal
)

function App.InjectOwnedBanner(tryOnLabel)
    local tryBtn = tryOnLabel.Parent
    while tryBtn and not tryBtn:IsA("GuiButton") and tryBtn.Parent ~= CoreGui do
        tryBtn = tryBtn.Parent
    end
    local row = tryBtn and tryBtn.Parent
    if not row or row:FindFirstChild("FakeOwnedBanner") then return end

    local h = (tryBtn.AbsoluteSize.Y > 10) and tryBtn.AbsoluteSize.Y or 34
    local banner = Instance.new("TextButton")
    banner.Name = "FakeOwnedBanner"
    banner.Size = UDim2.new(0, 290, 0, h)
    banner.BackgroundColor3 = Color3.fromRGB(32, 34, 40)
    banner.BorderSizePixel = 0
    banner.Text = ""
    banner.LayoutOrder = -100
    banner.Parent = row
    Instance.new("UICorner", banner).CornerRadius = UDim.new(0, 8)

    local icon = Instance.new("TextLabel")
    icon.Size = UDim2.new(0, 18, 0, 18)
    icon.Position = UDim2.new(0, 11, 0.5, -9)
    icon.BackgroundTransparency = 1
    icon.FontFace = BUILDER_BOLD
    icon.Text = "shopping-basket-check"
    icon.TextSize = 16
    icon.TextColor3 = Color3.fromRGB(235, 237, 242)
    icon.Parent = banner

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -38, 1, 0)
    lbl.Position = UDim2.new(0, 34, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = "Owned Items (1)"
    lbl.TextColor3 = Color3.fromRGB(235, 237, 242)
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = banner
end

function App.GetSingleItemCard(priceObj)
    local curr = priceObj.Parent
    for _ = 1, 6 do
        if not curr or curr == CoreGui or curr:IsA("ScrollingFrame") then break end
        local thumbs = {}
        for _, desc in ipairs(curr:GetDescendants()) do
            if desc:IsA("ImageLabel") and desc.Image ~= "" then
                local w, h = desc.AbsoluteSize.X, desc.AbsoluteSize.Y
                if w >= 50 and w <= 105 and math.abs(w - h) <= 4 then
                    table.insert(thumbs, desc)
                end
            end
        end
        if #thumbs == 1 then
            return curr, thumbs[1]
        elseif #thumbs > 1 then
            return nil, nil
        end
        curr = curr.Parent
    end
    return nil, nil
end

function App.IsLimitedCard(card, thumb)
    for _, desc in ipairs(card:GetDescendants()) do
        if desc:IsA("TextLabel") and (desc.Text:find("#", 1, true) or desc.Text == "Sold Out") then
            return true
        elseif desc:IsA("ImageLabel") and desc ~= thumb and desc.Image ~= "" then
            local w, h = desc.AbsoluteSize.X, desc.AbsoluteSize.Y
            if w >= 12 and w <= 45 and h >= 12 and h <= 45 then
                if math.abs(desc.AbsolutePosition.X - thumb.AbsolutePosition.X) <= 70 and math.abs(desc.AbsolutePosition.Y - thumb.AbsolutePosition.Y) <= 70 then
                    return true
                end
            end
        end
    end
    return false
end

function App.UpdateTabBadge(nameLabel, badgeType)
    local row = nameLabel.Parent
    if not row then return end

    local isPopup = false
    local curr = row
    for _ = 1, 4 do
        if not curr or curr == CoreGui then break end
        for _, d in ipairs(curr:GetDescendants()) do
            if d:IsA("TextLabel") and d ~= nameLabel and (d.Text:sub(1, 1) == "@" or d.Text == "Examine Avatar" or d.Text == "Friend request") then
                isPopup = true
                break
            end
        end
        if isPopup then break end
        curr = curr.Parent
    end

    local badge = row:FindFirstChild("FakeHexBadge")
    if not badgeType or isPopup then
        if badge then badge:Destroy() end
        return
    end

    if not badge then
        badge = Instance.new("TextLabel")
        badge.Name = "FakeHexBadge"
        badge.Size = UDim2.new(0, 18, 0, 18)
        badge.BackgroundTransparency = 1
        badge.TextSize = 15
        badge.LayoutOrder = nameLabel.LayoutOrder - 1
        badge.Parent = row
    end

    if badgeType == "Plus" then
        badge.FontFace = BUILDER_REG
        badge.Text = "roblox-plus"
        badge.TextColor3 = Color3.fromRGB(235, 237, 242)
    else
        badge.FontFace = BUILDER_BOLD
        badge.Text = "verified"
        badge.TextColor3 = Color3.fromRGB(51, 149, 255)
    end

    if not row:FindFirstChildOfClass("UIListLayout") then
        badge.Position = UDim2.new(
            nameLabel.Position.X.Scale,
            nameLabel.Position.X.Offset - 22,
            nameLabel.Position.Y.Scale,
            nameLabel.Position.Y.Offset + math.floor((nameLabel.AbsoluteSize.Y - 18) / 2)
        )
    end
end
-- =========================================================================
-- МОДУЛЬ: FAKE ECONOMY & INTERACTIVE PURCHASE (Вкладка Balance)
-- =========================================================================
App.FakeRobux = 1480250
App.FakeEconomyEnabled = true
App.PurchasedItems = App.PurchasedItems or {}
App.HookedBuyButtons = setmetatable({}, { __mode = "k" })

function App.FormatRobux(amount)
	local formatted = tostring(math.floor(tonumber(amount) or 0))
	while true do
		local k
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return formatted
end

function App.PlayPurchaseSound()
	local snd = Instance.new("Sound")
	snd.SoundId = "rbxassetid://131961136"
	snd.Volume = 0.6
	snd.Parent = game:GetService("SoundService")
	snd:Play()
	game:GetService("Debris"):AddItem(snd, 2)
end

function App.ShowNativeBuyPrompt(itemName, priceNum, onConfirm)
	local coreGui = game:GetService("CoreGui")
	local old = coreGui:FindFirstChild("ThreeSHubBuyPrompt")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "ThreeSHubBuyPrompt"
	gui.DisplayOrder = 99999
	gui.IgnoreGuiInset = true
	gui.Parent = coreGui

	local overlay = Instance.new("Frame")
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	overlay.BackgroundTransparency = 0.45
	overlay.Parent = gui

	local modal = Instance.new("Frame")
	modal.Size = UDim2.fromOffset(380, 215)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.BackgroundColor3 = Color3.fromRGB(25, 27, 29)
	modal.BorderSizePixel = 0
	modal.Parent = overlay

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = modal

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(55, 58, 64)
	stroke.Thickness = 1
	stroke.Parent = modal

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -32, 0, 36)
	title.Position = UDim2.fromOffset(16, 8)
	title.BackgroundTransparency = 1
	title.Text = "Buy Item"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 18
	title.Parent = modal

	local desc = Instance.new("TextLabel")
	desc.Size = UDim2.new(1, -32, 0, 56)
	desc.Position = UDim2.fromOffset(16, 48)
	desc.BackgroundTransparency = 1
	desc.TextWrapped = true
	desc.RichText = true
	desc.Text = string.format(
		'Would you like to buy <b>"%s"</b> for <font color="#00B06F"><b>R$ %s</b></font>?',
		tostring(itemName or "Limited Item"),
		App.FormatRobux(priceNum)
	)
	desc.TextColor3 = Color3.fromRGB(210, 214, 220)
	desc.Font = Enum.Font.Gotham
	desc.TextSize = 14
	desc.Parent = modal

	local afterText = Instance.new("TextLabel")
	afterText.Size = UDim2.new(1, -32, 0, 22)
	afterText.Position = UDim2.fromOffset(16, 110)
	afterText.BackgroundTransparency = 1
	afterText.Text = "Your balance after this transaction will be R$ " .. App.FormatRobux(math.max(0, App.FakeRobux - priceNum))
	afterText.TextColor3 = Color3.fromRGB(145, 150, 160)
	afterText.Font = Enum.Font.Gotham
	afterText.TextSize = 12
	afterText.Parent = modal

	local cancelBtn = Instance.new("TextButton")
	cancelBtn.Size = UDim2.new(0.5, -22, 0, 38)
	cancelBtn.Position = UDim2.new(0, 16, 1, -52)
	cancelBtn.BackgroundColor3 = Color3.fromRGB(45, 48, 54)
	cancelBtn.Text = "Cancel"
	cancelBtn.TextColor3 = Color3.fromRGB(230, 230, 235)
	cancelBtn.Font = Enum.Font.GothamSemibold
	cancelBtn.TextSize = 14
	cancelBtn.Parent = modal
	Instance.new("UICorner", cancelBtn).CornerRadius = UDim.new(0, 8)

	local buyBtn = Instance.new("TextButton")
	buyBtn.Size = UDim2.new(0.5, -22, 0, 38)
	buyBtn.Position = UDim2.new(0.5, 6, 1, -52)
	buyBtn.BackgroundColor3 = Color3.fromRGB(0, 176, 111)
	buyBtn.Text = "Buy"
	buyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	buyBtn.Font = Enum.Font.GothamBold
	buyBtn.TextSize = 14
	buyBtn.Parent = modal
	Instance.new("UICorner", buyBtn).CornerRadius = UDim.new(0, 8)

	cancelBtn.MouseButton1Click:Connect(function()
		gui:Destroy()
	end)

	buyBtn.MouseButton1Click:Connect(function()
		if App.FakeRobux >= priceNum then
			App.FakeRobux = App.FakeRobux - priceNum
			if App.UpdateBalanceDisplay then App.UpdateBalanceDisplay() end
			App.PlayPurchaseSound()
			if onConfirm then onConfirm() end
		else
			buyBtn.Text = "Insufficient R$"
			buyBtn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
			task.wait(0.8)
		end
		if gui and gui.Parent then gui:Destroy() end
	end)
end

function App.ProcessFakeEconomy()
	if not App.FakeEconomyEnabled then return end
	local coreGui = game:GetService("CoreGui")

	-- 1. Подмена баланса Robux в верхних/системных меню Roblox
	for _, obj in ipairs(coreGui:GetDescendants()) do
		if obj:IsA("TextLabel") and obj.Visible then
			local n = obj.Name:lower()
			if n:find("robux") or n:find("balance") or n:find("currency") then
				if tonumber((obj.Text:gsub("[,%sR$]", ""))) then
					obj.Text = App.FormatRobux(App.FakeRobux)
				end
			end
		end
	end

	-- 2. Перехват кнопок цены в Examine Avatar (при просмотре своего профиля)
	local inspectMenu = coreGui:FindFirstChild("InspectMenu", true)
	if not inspectMenu or not inspectMenu.Visible then return end

	local isSelf = false
	for _, lbl in ipairs(inspectMenu:GetDescendants()) do
		if lbl:IsA("TextLabel") and lbl.Text:find(game:GetService("Players").LocalPlayer.Name .. "'s Avatar", 1, true) then
			isSelf = true
			break
		end
	end
	if not isSelf then return end

	for _, btn in ipairs(inspectMenu:GetDescendants()) do
		if (btn:IsA("TextButton") or btn:IsA("ImageButton")) and btn.Visible then
			local priceLabel = nil
			local itemTitle = "Catalog Item"

			for _, child in ipairs(btn:GetDescendants()) do
				if child:IsA("TextLabel") then
					local clean = child.Text:gsub("[,%s]", "")
					if tonumber(clean) and tonumber(clean) > 0 then
						priceLabel = child
					end
				end
			end

			if priceLabel then
				local parentCard = btn.Parent
				if parentCard then
					for _, sibling in ipairs(parentCard:GetDescendants()) do
						if sibling:IsA("TextLabel") and sibling ~= priceLabel and #sibling.Text > 2 and not tonumber((sibling.Text:gsub("[,%s]", ""))) then
							itemTitle = sibling.Text
							break
						end
					end
				end

				if App.PurchasedItems[itemTitle] then
					priceLabel.Text = "Owned"
					for _, ic in ipairs(btn:GetDescendants()) do
						if ic:IsA("ImageLabel") then ic.Visible = false end
					end
				elseif not App.HookedBuyButtons[btn] then
					App.HookedBuyButtons[btn] = true
					btn.MouseButton1Click:Connect(function()
						local rawPrice = tonumber((priceLabel.Text:gsub("[,%s]", ""))) or 0
						if rawPrice > 0 and not App.PurchasedItems[itemTitle] then
							App.ShowNativeBuyPrompt(itemTitle, rawPrice, function()
								App.PurchasedItems[itemTitle] = true
								priceLabel.Text = "Owned"
								for _, ic in ipairs(btn:GetDescendants()) do
									if ic:IsA("ImageLabel") then ic.Visible = false end
								end
							end)
						end
					end)
				end
			end
		end
	end
end

function App.BuildBalanceTab(parentPage)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -16, 0, 110)
	card.Position = UDim2.fromOffset(8, 8)
	card.BackgroundColor3 = Color3.fromRGB(24, 24, 31)
	card.Parent = parentPage
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -24, 0, 24)
	header.Position = UDim2.fromOffset(12, 10)
	header.BackgroundTransparency = 1
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Text = "LOCAL ROBUX BALANCE"
	header.TextColor3 = Color3.fromRGB(140, 142, 155)
	header.Font = Enum.Font.GothamBold
	header.TextSize = 11
	header.Parent = card

	local balLabel = Instance.new("TextLabel")
	balLabel.Size = UDim2.new(1, -24, 0, 42)
	balLabel.Position = UDim2.fromOffset(12, 34)
	balLabel.BackgroundTransparency = 1
	balLabel.TextXAlignment = Enum.TextXAlignment.Left
	balLabel.Text = "R$ " .. App.FormatRobux(App.FakeRobux)
	balLabel.TextColor3 = Color3.fromRGB(0, 210, 130)
	balLabel.Font = Enum.Font.GothamBlack
	balLabel.TextSize = 28
	balLabel.Parent = card

	App.UpdateBalanceDisplay = function()
		if balLabel and balLabel.Parent then
			balLabel.Text = "R$ " .. App.FormatRobux(App.FakeRobux)
		end
	end

	local inputBox = Instance.new("TextBox")
	inputBox.Size = UDim2.new(1, -16, 0, 36)
	inputBox.Position = UDim2.fromOffset(8, 128)
	inputBox.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
	inputBox.PlaceholderText = "Введи свой баланс (например: 5000000)..."
	inputBox.Text = ""
	inputBox.TextColor3 = Color3.fromRGB(240, 240, 245)
	inputBox.Font = Enum.Font.GothamSemibold
	inputBox.TextSize = 13
	inputBox.Parent = parentPage
	Instance.new("UICorner", inputBox).CornerRadius = UDim.new(0, 8)

	inputBox.FocusLost:Connect(function()
		local val = tonumber((inputBox.Text:gsub("[,%s]", "")))
		if val then
			App.FakeRobux = math.max(0, math.floor(val))
			App.UpdateBalanceDisplay()
			inputBox.Text = ""
		end
	end)

	local presets = {
		{ label = "+100K R$", add = 100000 },
		{ label = "+1M R$", add = 1000000 },
		{ label = "999M R$", set = 999999999 },
	}

	for i, p in ipairs(presets) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0.32, -4, 0, 34)
		b.Position = UDim2.new((i - 1) * 0.34, 8, 0, 174)
		b.BackgroundColor3 = Color3.fromRGB(36, 37, 48)
		b.Text = p.label
		b.TextColor3 = Color3.fromRGB(235, 235, 245)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 12
		b.Parent = parentPage
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

		b.MouseButton1Click:Connect(function()
			if p.set then
				App.FakeRobux = p.set
			else
				App.FakeRobux = App.FakeRobux + p.add
			end
			App.UpdateBalanceDisplay()
		end)
	end
end

-- ==================== ЕДИНЫЙ ФОНОВЫЙ ДВИЖОК ====================
task.spawn(function()
    while task.wait(0.35) do
            pcall(App.ProcessFakeEconomy)
        -- 1. Спуфер Tab/ESC, ник над головой и значки в Tab
        for origId, data in pairs(App.SpoofDB) do
            local p = data.Player
            if p and p.Parent then
                pcall(function()
                    if p.DisplayName ~= data.NewDisplay then p.DisplayName = data.NewDisplay end
                    if p.Name ~= data.NewName then p.Name = data.NewName end
                end)

                local customHead = App.HeadNames[origId]
                if p.Character then
                    local hum = p.Character:FindFirstChildOfClass("Humanoid")
                    if hum then
                        local targetHeadTxt = (customHead and customHead ~= "") and customHead or data.NewDisplay
                        if hum.DisplayName ~= targetHeadTxt then
                            hum.DisplayName = targetHeadTxt
                        end
                    end
                    if customHead and customHead ~= "" then
                        for _, obj in ipairs(p.Character:GetDescendants()) do
                            if obj:IsA("TextLabel") then
                                local t = obj.Text
                                if t == data.OrigName or t == data.OrigDisplay or t == data.NewName or t == data.NewDisplay then
                                    obj.Text = customHead
                                end
                            end
                        end
                    end
                end

                local badgeType = App.Badges[origId]

                for _, guiName in ipairs({"PlayerList", "RobloxGui"}) do
                    local root = CoreGui:FindFirstChild(guiName)
                    if root then
                        for _, obj in ipairs(root:GetDescendants()) do
                            if obj:IsA("TextLabel") and obj.Name ~= "FakeHexBadge" then
                                local txt = obj.Text
                                if txt == data.OrigDisplay and data.NewDisplay ~= "" then
                                    obj.Text = data.NewDisplay
                                elseif txt == data.OrigName and data.NewName ~= "" then
                                    obj.Text = data.NewName
                                elseif txt == ("@" .. data.OrigName) and data.NewName ~= "" then
                                    obj.Text = "@" .. data.NewName
                                end

                                if guiName == "PlayerList" and (obj.Text == data.NewDisplay or obj.Text == data.NewName) then
                                    App.UpdateTabBadge(obj, badgeType)
                                end
                            elseif obj:IsA("ImageLabel") and data.NewId ~= data.OrigId then
                                local img = obj.Image
                                if img:find(tostring(data.OrigId), 1, true) then
                                    obj.Image = img:gsub(tostring(data.OrigId), tostring(data.NewId))
                                end
                            end
                        end
                    end
                end
            end
        end

        -- 2. Проверка, открыт ли в Examine Avatar именно твой профиль
        local isViewingSelf = false
        local mySpoof = App.SpoofDB[me.UserId]
        local myNames = {me.Name:lower(), me.DisplayName:lower()}
        if mySpoof then
            if mySpoof.NewName ~= "" then table.insert(myNames, mySpoof.NewName:lower()) end
            if mySpoof.NewDisplay ~= "" then table.insert(myNames, mySpoof.NewDisplay:lower()) end
        end

        for _, obj in ipairs(CoreGui:GetDescendants()) do
            if obj:IsA("TextLabel") and obj.Visible then
                local low = obj.Text:lower()
                if low:find("'s avatar", 1, true) or low:find("аватар ", 1, true) then
                    for _, n in ipairs(myNames) do
                        if n ~= "" and low:find(n, 1, true) then
                            isViewingSelf = true
                            break
                        end
                    end
                    break
                end
            end
        end

        -- 3. Подмена Owned и плашки Owned Items (1) ТОЛЬКО в своём профиле
        if App.SpoofOwned and isViewingSelf then
            for _, obj in ipairs(CoreGui:GetDescendants()) do
                if obj:IsA("TextLabel") and obj.Visible then
                    local t = obj.Text
                    if t:find("Try On", 1, true) then
                        App.InjectOwnedBanner(obj)
                    end

                    local clean = t:gsub("\u{E002}", ""):gsub("%s+", "")
                    local isPrice = (clean:match("^[%d,]+$") or clean == "SoldOut" or clean == "OffSale" or clean == "Free" or clean == "Owned")

                    if isPrice and t ~= "" and not t:find("Total", 1, true) and not t:find("·", 1, true) and not t:find("#", 1, true) then
                        local card, thumb = App.GetSingleItemCard(obj)
                        if card and thumb then
                            if not App.PriceCache[obj] and clean ~= "Owned" then
                                App.PriceCache[obj] = t
                            end
                            local origText = App.PriceCache[obj] or t
                            local origClean = origText:gsub("\u{E002}", ""):gsub("%s+", "")

                            if App.IsLimitedCard(card, thumb) then
                                if origClean == "SoldOut" then
                                    local title = ""
                                    for _, lbl in ipairs(card:GetDescendants()) do
                                        if lbl:IsA("TextLabel") and lbl ~= obj and not lbl.Text:find("·", 1, true) and #lbl.Text > 2 then
                                            title = lbl.Text:lower()
                                            break
                                        end
                                    end
                                    for key, priceStr in pairs(App.FallbackPrices) do
                                        if title:find(key, 1, true) then
                                            obj.Text = "\u{E002}" .. priceStr
                                            obj.TextColor3 = Color3.fromRGB(235, 237, 242)
                                            break
                                        end
                                    end
                                elseif obj.Text ~= origText then
                                    obj.Text = origText
                                end
                            else
                                obj.Text = "Owned"
                                obj.TextColor3 = Color3.fromRGB(205, 208, 215)
                                local p = obj.Parent
                                for _ = 1, 2 do
                                    if not p or p == card then break end
                                    for _, sib in ipairs(p:GetChildren()) do
                                        if sib ~= obj then
                                            if sib:IsA("ImageLabel") or sib:IsA("ImageButton") then
                                                if sib.AbsoluteSize.X <= 28 then sib.Visible = false end
                                            elseif sib:IsA("TextLabel") and sib.AbsoluteSize.X <= 28 then
                                                sib.Visible = false
                                            end
                                        end
                                    end
                                    p = p.Parent
                                end
                            end
                        end
                    end
                end
            end
        elseif not isViewingSelf then
            for _, obj in ipairs(CoreGui:GetDescendants()) do
                if obj.Name == "FakeOwnedBanner" then
                    obj:Destroy()
                end
            end
        end
    end
end)
-- ==================== КАРКАС ИНТЕРФЕЙСА 3S HUB ====================
local Gui = Instance.new("ScreenGui")
Gui.Name = "ThreeSHubAllInOne"
Gui.ResetOnSpawn = false
pcall(function() Gui.Parent = CoreGui end)
if not Gui.Parent then Gui.Parent = me:WaitForChild("PlayerGui") end

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 770, 0, 500)
Main.Position = UDim2.new(0.5, -385, 0.5, -250)
Main.BackgroundColor3 = Color3.fromRGB(15, 15, 19)
Main.Active = true
Main.Draggable = true
Main.Parent = Gui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", Main).Color = Color3.fromRGB(38, 38, 46)

local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0, 175, 1, 0)
Sidebar.BackgroundColor3 = Color3.fromRGB(19, 19, 24)
Sidebar.Parent = Main
Instance.new("UICorner", Sidebar).CornerRadius = UDim.new(0, 10)

local Logo = Instance.new("TextLabel")
Logo.Size = UDim2.new(1, -20, 0, 28)
Logo.Position = UDim2.new(0, 14, 0, 10)
Logo.BackgroundTransparency = 1
Logo.RichText = true
Logo.Text = '<font color="#787885"><s>3shub</s></font> lasered by fallendivine'
Logo.TextColor3 = Color3.fromRGB(245, 245, 250)
Logo.Font = Enum.Font.GothamBold
Logo.TextSize = 10
Logo.TextWrapped = true
Logo.TextXAlignment = Enum.TextXAlignment.Left
Logo.Parent = Sidebar

local StatusDot = Instance.new("TextLabel")
StatusDot.Size = UDim2.new(1, -20, 0, 16)
StatusDot.Position = UDim2.new(0, 16, 0, 40)
StatusDot.BackgroundTransparency = 1
StatusDot.Text = "● All Systems Ready [RShift]"
StatusDot.TextColor3 = Color3.fromRGB(70, 210, 120)
StatusDot.Font = Enum.Font.GothamSemibold
StatusDot.TextSize = 10
StatusDot.TextXAlignment = Enum.TextXAlignment.Left
StatusDot.Parent = Sidebar

local AvatarVP = Instance.new("ViewportFrame")
AvatarVP.Size = UDim2.new(0, 40, 0, 40)
AvatarVP.Position = UDim2.new(0, 12, 1, -52)
AvatarVP.BackgroundColor3 = Color3.fromRGB(26, 26, 32)
AvatarVP.Parent = Sidebar
Instance.new("UICorner", AvatarVP).CornerRadius = UDim.new(1, 0)
App.UI.AvatarVP = AvatarVP

local TargetNameLbl = Instance.new("TextLabel")
TargetNameLbl.Size = UDim2.new(1, -60, 0, 18)
TargetNameLbl.Position = UDim2.new(0, 58, 1, -48)
TargetNameLbl.BackgroundTransparency = 1
TargetNameLbl.Text = me.Name
TargetNameLbl.TextColor3 = Color3.fromRGB(240, 240, 245)
TargetNameLbl.Font = Enum.Font.GothamBold
TargetNameLbl.TextSize = 12
TargetNameLbl.TextXAlignment = Enum.TextXAlignment.Left
TargetNameLbl.TextTruncate = Enum.TextTruncate.AtEnd
TargetNameLbl.Parent = Sidebar
App.UI.TargetNameLbl = TargetNameLbl

local TargetSubLbl = Instance.new("TextLabel")
TargetSubLbl.Size = UDim2.new(1, -60, 0, 14)
TargetSubLbl.Position = UDim2.new(0, 58, 1, -30)
TargetSubLbl.BackgroundTransparency = 1
TargetSubLbl.Text = "Target: Self"
TargetSubLbl.TextColor3 = Color3.fromRGB(130, 130, 145)
TargetSubLbl.Font = Enum.Font.Gotham
TargetSubLbl.TextSize = 10
TargetSubLbl.TextXAlignment = Enum.TextXAlignment.Left
TargetSubLbl.Parent = Sidebar
App.UI.TargetSubLbl = TargetSubLbl

local Pages = {}
local NavBtns = {}
local tabNames = {"Catalog", "Morpher", "Spoofer", "Badges", "Outfits", "Players", "Balance"}


local function switchTab(name)
    for k, page in pairs(Pages) do page.Visible = (k == name) end
    for k, btn in pairs(NavBtns) do
        btn.BackgroundColor3 = (k == name) and Color3.fromRGB(32, 32, 42) or Color3.fromRGB(19, 19, 24)
        btn.TextColor3 = (k == name) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(145, 145, 160)
    end
end
App.SwitchTab = switchTab

for i, tName in ipairs(tabNames) do
    local p = Instance.new("Frame")
    p.Size = UDim2.new(1, -175, 1, 0)
    p.Position = UDim2.new(0, 175, 0, 0)
    p.BackgroundTransparency = 1
    p.Visible = (i == 1)
    p.Parent = Main
    Pages[tName] = p

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -20, 0, 32)
    btn.Position = UDim2.new(0, 10, 0, 68 + (i - 1) * 36)
    btn.BackgroundColor3 = (i == 1) and Color3.fromRGB(32, 32, 42) or Color3.fromRGB(19, 19, 24)
    btn.Text = "   " .. tName
    btn.TextColor3 = (i == 1) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(145, 145, 160)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 12
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.Parent = Sidebar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    NavBtns[tName] = btn
    btn.MouseButton1Click:Connect(function() switchTab(tName) end)
end

App.UI.Main = Main
App.UI.Pages = Pages
if App.BuildBalanceTab then App.BuildBalanceTab(App.UI.Pages.Balance) end

-- ==================== 3D-РЕНДЕР АВАТАРА И КАТАЛОГ ====================
function App.UpdateLiveAvatar()
    local vp = App.UI.AvatarVP
    if not vp then return end
    for _, v in ipairs(vp:GetChildren()) do v:Destroy() end

    local cam = Instance.new("Camera")
    cam.Parent = vp
    vp.CurrentCamera = cam

    local char = App.Target and App.Target.Character
    if not char then return end

    char.Archivable = true
    local clone = char:Clone()
    char.Archivable = false

    for _, d in ipairs(clone:GetDescendants()) do
        if d:IsA("BaseScript") or d:IsA("Sound") then d:Destroy() end
    end

    local wm = Instance.new("WorldModel")
    wm.Parent = vp
    clone.Parent = wm

    local head = clone:FindFirstChild("Head")
    if head then
        cam.CFrame = CFrame.new(head.Position + head.CFrame.LookVector * 2.6 + Vector3.new(0, 0.2, 0), head.Position)
    end
end

function App.RenderItem3D(vp, previewId)
    task.spawn(function()
        local obj = App.FetchModel(previewId)
        if not obj or not vp or not vp.Parent then return end

        local cam = Instance.new("Camera")
        cam.Parent = vp
        vp.CurrentCamera = cam

        local wm = Instance.new("WorldModel")
        wm.Parent = vp
        obj.Parent = wm

        local cf, size
        if obj:IsA("Model") then
            cf, size = obj:GetBoundingBox()
        elseif obj:IsA("BasePart") then
            cf, size = obj.CFrame, obj.Size
        end

        if cf and size then
            local maxDim = math.max(size.X, size.Y, size.Z, 1)
            local dist = maxDim * 1.45
            cam.CFrame = CFrame.new(cf.Position + Vector3.new(dist * 0.45, dist * 0.25, dist), cf.Position)
        end
    end)
end

-- Вкладка Catalog
local CatPage = App.UI.Pages.Catalog

local SearchBox = Instance.new("TextBox")
SearchBox.Size = UDim2.new(0.55, -20, 0, 32)
SearchBox.Position = UDim2.new(0, 16, 0, 14)
SearchBox.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
SearchBox.Text = ""
SearchBox.PlaceholderText = "Поиск в каталоге..."
SearchBox.TextColor3 = Color3.fromRGB(240, 240, 245)
SearchBox.Font = Enum.Font.Gotham
SearchBox.TextSize = 12
SearchBox.TextXAlignment = Enum.TextXAlignment.Left
SearchBox.Parent = CatPage
Instance.new("UICorner", SearchBox).CornerRadius = UDim.new(0, 6)
Instance.new("UIPadding", SearchBox).PaddingLeft = UDim.new(0, 10)

local CustomIdBox = Instance.new("TextBox")
CustomIdBox.Size = UDim2.new(0.28, -10, 0, 32)
CustomIdBox.Position = UDim2.new(0.55, 4, 0, 14)
CustomIdBox.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
CustomIdBox.Text = ""
CustomIdBox.PlaceholderText = "Asset ID..."
CustomIdBox.TextColor3 = Color3.fromRGB(240, 240, 245)
CustomIdBox.Font = Enum.Font.Gotham
CustomIdBox.TextSize = 12
CustomIdBox.Parent = CatPage
Instance.new("UICorner", CustomIdBox).CornerRadius = UDim.new(0, 6)

local AddIdBtn = Instance.new("TextButton")
AddIdBtn.Size = UDim2.new(0.17, -14, 0, 32)
AddIdBtn.Position = UDim2.new(0.83, 0, 0, 14)
AddIdBtn.BackgroundColor3 = Color3.fromRGB(45, 105, 220)
AddIdBtn.Text = "+ Надеть"
AddIdBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
AddIdBtn.Font = Enum.Font.GothamBold
AddIdBtn.TextSize = 11
AddIdBtn.Parent = CatPage
Instance.new("UICorner", AddIdBtn).CornerRadius = UDim.new(0, 6)

local CatScroll = Instance.new("ScrollingFrame")
CatScroll.Size = UDim2.new(1, -32, 1, -60)
CatScroll.Position = UDim2.new(0, 16, 0, 54)
CatScroll.BackgroundTransparency = 1
CatScroll.ScrollBarThickness = 4
CatScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
CatScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
CatScroll.Parent = CatPage

local CatGrid = Instance.new("UIGridLayout")
CatGrid.CellSize = UDim2.new(0, 172, 0, 175)
CatGrid.CellPadding = UDim2.new(0, 10, 0, 10)
CatGrid.Parent = CatScroll

local CatCards = {}

function App.RefreshCatalogUI()
    if not App.Target then return end
    App.RegisterPlayer(App.Target)
    local st = App.Equipped[App.Target.UserId]

    for _, entry in ipairs(CatCards) do
        local item = entry.Item
        local active = false
        if item.Type == "Headless" then active = st.Headless
        elseif item.Type == "Korblox" then active = st.Korblox
        else active = (st.Assets[item.Id] == true) end

        entry.Btn.BackgroundColor3 = active and Color3.fromRGB(35, 145, 80) or Color3.fromRGB(32, 32, 42)
        entry.Btn.Text = active and "Снять" or "Надеть"
        entry.Stroke.Color = active and Color3.fromRGB(70, 210, 120) or Color3.fromRGB(40, 40, 50)
    end
end

local function buildCatalogCards(filterText)
    for _, v in ipairs(CatScroll:GetChildren()) do
        if v:IsA("Frame") then v:Destroy() end
    end
    CatCards = {}
    local q = (filterText or ""):lower()

    for _, item in ipairs(App.Catalog) do
        if q == "" or item.Name:lower():find(q, 1, true) then
            local card = Instance.new("Frame")
            card.BackgroundColor3 = Color3.fromRGB(21, 21, 27)
            card.Parent = CatScroll
            Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
            local st = Instance.new("UIStroke", card)
            st.Color = Color3.fromRGB(40, 40, 50)

            local vp = Instance.new("ViewportFrame")
            vp.Size = UDim2.new(1, -16, 0, 96)
            vp.Position = UDim2.new(0, 8, 0, 8)
            vp.BackgroundColor3 = Color3.fromRGB(16, 16, 21)
            vp.Parent = card
            Instance.new("UICorner", vp).CornerRadius = UDim.new(0, 6)
            App.RenderItem3D(vp, item.PreviewId or item.Id)

            local nameLbl = Instance.new("TextLabel")
            nameLbl.Size = UDim2.new(1, -16, 0, 20)
            nameLbl.Position = UDim2.new(0, 8, 0, 108)
            nameLbl.BackgroundTransparency = 1
            nameLbl.Text = item.Name
            nameLbl.TextColor3 = Color3.fromRGB(235, 235, 242)
            nameLbl.Font = Enum.Font.GothamBold
            nameLbl.TextSize = 11
            nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
            nameLbl.Parent = card

            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(1, -16, 0, 30)
            btn.Position = UDim2.new(0, 8, 1, -38)
            btn.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
            btn.Text = "Надеть"
            btn.TextColor3 = Color3.fromRGB(255, 255, 255)
            btn.Font = Enum.Font.GothamBold
            btn.TextSize = 11
            btn.Parent = card
            Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

            btn.MouseButton1Click:Connect(function()
                if not App.Target or not App.Target.Character then return end
                App.RegisterPlayer(App.Target)
                local stData = App.Equipped[App.Target.UserId]
                if item.Type == "Headless" then
                    stData.Headless = not stData.Headless
                    App.ApplyHeadless(App.Target.Character, stData.Headless)
                elseif item.Type == "Korblox" then
                    stData.Korblox = not stData.Korblox
                    App.ApplyKorblox(App.Target.Character, stData.Korblox)
                else
                    stData.Assets[item.Id] = not stData.Assets[item.Id]
                    App.EquipAsset(App.Target.Character, item.Id, stData.Assets[item.Id])
                end
                App.RefreshCatalogUI()
                App.UpdateLiveAvatar()
            end)

            table.insert(CatCards, {Item = item, Btn = btn, Stroke = st})
        end
    end
    App.RefreshCatalogUI()
end

buildCatalogCards("")
SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
    buildCatalogCards(SearchBox.Text)
end)

AddIdBtn.MouseButton1Click:Connect(function()
    local id = tonumber(CustomIdBox.Text:match("%d+"))
    if not id or not App.Target or not App.Target.Character then return end
    App.RegisterPlayer(App.Target)
    App.Equipped[App.Target.UserId].Assets[id] = true
    App.EquipAsset(App.Target.Character, id, true)
    App.RefreshCatalogUI()
    App.UpdateLiveAvatar()
end)
-- ==================== ВКЛАДКА MORPHER ====================
local MorphPage = App.UI.Pages.Morpher

local MTitle = Instance.new("TextLabel")
MTitle.Size = UDim2.new(1, -32, 0, 26)
MTitle.Position = UDim2.new(0, 16, 0, 14)
MTitle.BackgroundTransparency = 1
MTitle.Text = "Character Morpher (Полный скин по UserId)"
MTitle.TextColor3 = Color3.fromRGB(240, 240, 245)
MTitle.Font = Enum.Font.GothamBold
MTitle.TextSize = 15
MTitle.TextXAlignment = Enum.TextXAlignment.Left
MTitle.Parent = MorphPage

local MIdBox = Instance.new("TextBox")
MIdBox.Size = UDim2.new(1, -32, 0, 36)
MIdBox.Position = UDim2.new(0, 16, 0, 50)
MIdBox.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
MIdBox.Text = ""
MIdBox.PlaceholderText = "Введи UserId скина (например: 22375699)..."
MIdBox.TextColor3 = Color3.fromRGB(255, 255, 255)
MIdBox.Font = Enum.Font.Gotham
MIdBox.TextSize = 13
MIdBox.TextXAlignment = Enum.TextXAlignment.Left
MIdBox.Parent = MorphPage
Instance.new("UICorner", MIdBox).CornerRadius = UDim.new(0, 6)
Instance.new("UIPadding", MIdBox).PaddingLeft = UDim.new(0, 10)

local MMorphBtn = Instance.new("TextButton")
MMorphBtn.Size = UDim2.new(0.6, -20, 0, 38)
MMorphBtn.Position = UDim2.new(0, 16, 0, 96)
MMorphBtn.BackgroundColor3 = Color3.fromRGB(45, 105, 220)
MMorphBtn.Text = "Морфнуть выбранную цель"
MMorphBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MMorphBtn.Font = Enum.Font.GothamBold
MMorphBtn.TextSize = 13
MMorphBtn.Parent = MorphPage
Instance.new("UICorner", MMorphBtn).CornerRadius = UDim.new(0, 6)

local MResetBtn = Instance.new("TextButton")
MResetBtn.Size = UDim2.new(0.4, -20, 0, 38)
MResetBtn.Position = UDim2.new(0.6, 4, 0, 96)
MResetBtn.BackgroundColor3 = Color3.fromRGB(165, 50, 60)
MResetBtn.Text = "Сбросить скин"
MResetBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MResetBtn.Font = Enum.Font.GothamBold
MResetBtn.TextSize = 12
MResetBtn.Parent = MorphPage
Instance.new("UICorner", MResetBtn).CornerRadius = UDim.new(0, 6)

local MBackBtn = Instance.new("TextButton")
MBackBtn.Size = UDim2.new(0.5, -20, 0, 34)
MBackBtn.Position = UDim2.new(0, 16, 0, 146)
MBackBtn.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
MBackBtn.Text = "◀ Маска вглубь"
MBackBtn.TextColor3 = Color3.fromRGB(220, 225, 235)
MBackBtn.Font = Enum.Font.GothamSemibold
MBackBtn.TextSize = 12
MBackBtn.Parent = MorphPage
Instance.new("UICorner", MBackBtn).CornerRadius = UDim.new(0, 6)

local MFwdBtn = Instance.new("TextButton")
MFwdBtn.Size = UDim2.new(0.5, -20, 0, 34)
MFwdBtn.Position = UDim2.new(0.5, 4, 0, 146)
MFwdBtn.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
MFwdBtn.Text = "Маска вперёд ▶"
MFwdBtn.TextColor3 = Color3.fromRGB(220, 225, 235)
MFwdBtn.Font = Enum.Font.GothamSemibold
MFwdBtn.TextSize = 12
MFwdBtn.Parent = MorphPage
Instance.new("UICorner", MFwdBtn).CornerRadius = UDim.new(0, 6)

local MStatus = Instance.new("TextLabel")
MStatus.Size = UDim2.new(1, -32, 0, 20)
MStatus.Position = UDim2.new(0, 16, 0, 190)
MStatus.BackgroundTransparency = 1
MStatus.Text = string.format("Текущий сдвиг маски: %.2f", App.FaceOffsetZ)
MStatus.TextColor3 = Color3.fromRGB(130, 135, 145)
MStatus.Font = Enum.Font.Gotham
MStatus.TextSize = 11
MStatus.TextXAlignment = Enum.TextXAlignment.Left
MStatus.Parent = MorphPage

MMorphBtn.MouseButton1Click:Connect(function()
    local skinId = tonumber(MIdBox.Text:match("%d+"))
    if not skinId or not App.Target then return end
    App.Morphed[App.Target.UserId] = skinId
    if App.Target.Character then
        App.MorphCharacter(App.Target.Character, skinId)
    end
    App.UpdateLiveAvatar()
    MStatus.Text = "Морф применён для " .. App.Target.Name
    MStatus.TextColor3 = Color3.fromRGB(115, 225, 145)
end)

MResetBtn.MouseButton1Click:Connect(function()
    if not App.Target then return end
    App.Morphed[App.Target.UserId] = nil
    if App.Target.Character then
        App.MorphCharacter(App.Target.Character, App.Target.UserId)
    end
    App.UpdateLiveAvatar()
    MStatus.Text = "Скин сброшен"
    MStatus.TextColor3 = Color3.fromRGB(180, 185, 195)
end)

MBackBtn.MouseButton1Click:Connect(function()
    App.FaceOffsetZ = App.FaceOffsetZ + 0.04
    MStatus.Text = string.format("Текущий сдвиг маски: %.2f", App.FaceOffsetZ)
    if App.Target and App.Target.Character then App.ApplyFaceOffset(App.Target.Character) end
end)

MFwdBtn.MouseButton1Click:Connect(function()
    App.FaceOffsetZ = App.FaceOffsetZ - 0.04
    MStatus.Text = string.format("Текущий сдвиг маски: %.2f", App.FaceOffsetZ)
    if App.Target and App.Target.Character then App.ApplyFaceOffset(App.Target.Character) end
end)

-- ==================== ВКЛАДКА SPOOFER ====================
local SpoofPage = App.UI.Pages.Spoofer

local STitle = Instance.new("TextLabel")
STitle.Size = UDim2.new(1, -32, 0, 26)
STitle.Position = UDim2.new(0, 16, 0, 14)
STitle.BackgroundTransparency = 1
STitle.Text = "Tab, ESC & Examine Avatar Spoofer"
STitle.TextColor3 = Color3.fromRGB(240, 240, 245)
STitle.Font = Enum.Font.GothamBold
STitle.TextSize = 15
STitle.TextXAlignment = Enum.TextXAlignment.Left
STitle.Parent = SpoofPage

local function makeSBox(y, placeholder, def)
    local b = Instance.new("TextBox")
    b.Size = UDim2.new(1, -32, 0, 34)
    b.Position = UDim2.new(0, 16, 0, y)
    b.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
    b.PlaceholderText = placeholder
    b.Text = def
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.Font = Enum.Font.Gotham
    b.TextSize = 12
    b.TextXAlignment = Enum.TextXAlignment.Left
    b.Parent = SpoofPage
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    Instance.new("UIPadding", b).PaddingLeft = UDim.new(0, 10)
    return b
end

local SDispBox = makeSBox(48, "Display Name (в табе и ESC)", me.DisplayName)
local SUserBox = makeSBox(90, "Username без @", me.Name)
local SIdBox = makeSBox(132, "UserId для аватарки и Inspect", tostring(me.UserId))
App.UI.SDispBox = SDispBox
App.UI.SUserBox = SUserBox
App.UI.SIdBox = SIdBox

local SApplyBtn = Instance.new("TextButton")
SApplyBtn.Size = UDim2.new(1, -32, 0, 36)
SApplyBtn.Position = UDim2.new(0, 16, 0, 176)
SApplyBtn.BackgroundColor3 = Color3.fromRGB(45, 105, 220)
SApplyBtn.Text = "Применить в Tab и ESC"
SApplyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SApplyBtn.Font = Enum.Font.GothamBold
SApplyBtn.TextSize = 13
SApplyBtn.Parent = SpoofPage
Instance.new("UICorner", SApplyBtn).CornerRadius = UDim.new(0, 6)

SApplyBtn.MouseButton1Click:Connect(function()
    if not App.Target then return end
    App.RegisterPlayer(App.Target)
    local d = App.SpoofDB[App.Target.UserId]
    d.NewDisplay = SDispBox.Text ~= "" and SDispBox.Text or d.OrigDisplay
    d.NewName = SUserBox.Text:gsub("@", "") ~= "" and SUserBox.Text:gsub("@", "") or d.OrigName
    d.NewId = tonumber(SIdBox.Text:match("%d+")) or d.OrigId
    if App.Target == me then
        App.UI.TargetNameLbl.Text = d.NewDisplay
    end
end)

local SInspectBtn = Instance.new("TextButton")
SInspectBtn.Size = UDim2.new(1, -32, 0, 36)
SInspectBtn.Position = UDim2.new(0, 16, 0, 220)
SInspectBtn.BackgroundColor3 = Color3.fromRGB(35, 145, 80)
SInspectBtn.Text = "Открыть Examine Avatar (лимитки + цены)"
SInspectBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SInspectBtn.Font = Enum.Font.GothamBold
SInspectBtn.TextSize = 12
SInspectBtn.Parent = SpoofPage
Instance.new("UICorner", SInspectBtn).CornerRadius = UDim.new(0, 6)

SInspectBtn.MouseButton1Click:Connect(function()
    local inspectId = tonumber(SIdBox.Text:match("%d+")) or 2207291
    GuiService:CloseInspectMenu()
    task.wait(0.1)
    GuiService:InspectPlayerFromUserId(inspectId)
end)

local SOwnedBtn = Instance.new("TextButton")
SOwnedBtn.Size = UDim2.new(1, -32, 0, 32)
SOwnedBtn.Position = UDim2.new(0, 16, 0, 264)
SOwnedBtn.BackgroundColor3 = Color3.fromRGB(28, 85, 50)
SOwnedBtn.Text = "Owned & Owned Items (1) в своём профиле: ВКЛ"
SOwnedBtn.TextColor3 = Color3.fromRGB(160, 255, 190)
SOwnedBtn.Font = Enum.Font.GothamBold
SOwnedBtn.TextSize = 12
SOwnedBtn.Parent = SpoofPage
Instance.new("UICorner", SOwnedBtn).CornerRadius = UDim.new(0, 6)

SOwnedBtn.MouseButton1Click:Connect(function()
    App.SpoofOwned = not App.SpoofOwned
    SOwnedBtn.Text = App.SpoofOwned and "Owned & Owned Items (1) в своём профиле: ВКЛ" or "Owned & Owned Items (1) в своём профиле: ВЫКЛ"
    SOwnedBtn.BackgroundColor3 = App.SpoofOwned and Color3.fromRGB(28, 85, 50) or Color3.fromRGB(45, 30, 35)
end)

local presets = {
    {Name = "Linkmon99", Id = 2207291},
    {Name = "Stickmasterluke", Id = 80254},
    {Name = "SonOfSevenless", Id = 148931}
}
for i, pr in ipairs(presets) do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.333, -14, 0, 30)
    b.Position = UDim2.new((i - 1) * 0.333, 16, 0, 306)
    b.BackgroundColor3 = Color3.fromRGB(26, 26, 34)
    b.Text = pr.Name
    b.TextColor3 = Color3.fromRGB(210, 210, 225)
    b.Font = Enum.Font.GothamSemibold
    b.TextSize = 11
    b.Parent = SpoofPage
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(function()
        SIdBox.Text = tostring(pr.Id)
    end)
end
-- ==================== ВКЛАДКА BADGES & HEAD ====================
local BadgePage = App.UI.Pages.Badges

local BTitle = Instance.new("TextLabel")
BTitle.Size = UDim2.new(1, -32, 0, 26)
BTitle.Position = UDim2.new(0, 16, 0, 14)
BTitle.BackgroundTransparency = 1
BTitle.Text = "Значки в Tab (Roblox Plus) и Ник над головой"
BTitle.TextColor3 = Color3.fromRGB(240, 240, 245)
BTitle.Font = Enum.Font.GothamBold
BTitle.TextSize = 15
BTitle.TextXAlignment = Enum.TextXAlignment.Left
BTitle.Parent = BadgePage

local PlusBadgeBtn = Instance.new("TextButton")
PlusBadgeBtn.Size = UDim2.new(0.5, -20, 0, 38)
PlusBadgeBtn.Position = UDim2.new(0, 16, 0, 50)
PlusBadgeBtn.BackgroundColor3 = Color3.fromRGB(45, 105, 220)
PlusBadgeBtn.Text = "Roblox Plus (Tab)"
PlusBadgeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
PlusBadgeBtn.Font = Enum.Font.GothamBold
PlusBadgeBtn.TextSize = 12
PlusBadgeBtn.Parent = BadgePage
Instance.new("UICorner", PlusBadgeBtn).CornerRadius = UDim.new(0, 6)

local VerBadgeBtn = Instance.new("TextButton")
VerBadgeBtn.Size = UDim2.new(0.5, -20, 0, 38)
VerBadgeBtn.Position = UDim2.new(0.5, 4, 0, 50)
VerBadgeBtn.BackgroundColor3 = Color3.fromRGB(32, 125, 185)
VerBadgeBtn.Text = "Verified Галочка (Tab)"
VerBadgeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
VerBadgeBtn.Font = Enum.Font.GothamBold
VerBadgeBtn.TextSize = 12
VerBadgeBtn.Parent = BadgePage
Instance.new("UICorner", VerBadgeBtn).CornerRadius = UDim.new(0, 6)

local BStatus = Instance.new("TextLabel")
BStatus.Size = UDim2.new(1, -32, 0, 18)
BStatus.Position = UDim2.new(0, 16, 0, 94)
BStatus.BackgroundTransparency = 1
BStatus.Text = "Значок выбранной цели: Нет"
BStatus.TextColor3 = Color3.fromRGB(130, 135, 145)
BStatus.Font = Enum.Font.Gotham
BStatus.TextSize = 11
BStatus.TextXAlignment = Enum.TextXAlignment.Left
BStatus.Parent = BadgePage

PlusBadgeBtn.MouseButton1Click:Connect(function()
    if not App.Target then return end
    local id = App.Target.UserId
    App.Badges[id] = (App.Badges[id] == "Plus") and nil or "Plus"
    BStatus.Text = App.Badges[id] and ("Выдан Roblox Plus: " .. App.Target.Name) or "Значок снят"
    BStatus.TextColor3 = App.Badges[id] and Color3.fromRGB(115, 225, 145) or Color3.fromRGB(220, 120, 120)
end)

VerBadgeBtn.MouseButton1Click:Connect(function()
    if not App.Target then return end
    local id = App.Target.UserId
    App.Badges[id] = (App.Badges[id] == "Verified") and nil or "Verified"
    BStatus.Text = App.Badges[id] and ("Выдана Verified галочка: " .. App.Target.Name) or "Значок снят"
    BStatus.TextColor3 = App.Badges[id] and Color3.fromRGB(115, 190, 255) or Color3.fromRGB(220, 120, 120)
end)

local HTitle = Instance.new("TextLabel")
HTitle.Size = UDim2.new(1, -32, 0, 22)
HTitle.Position = UDim2.new(0, 16, 0, 128)
HTitle.BackgroundTransparency = 1
HTitle.Text = "Подмена текста над головой (Billboard / Humanoid)"
HTitle.TextColor3 = Color3.fromRGB(235, 235, 242)
HTitle.Font = Enum.Font.GothamBold
HTitle.TextSize = 13
HTitle.TextXAlignment = Enum.TextXAlignment.Left
HTitle.Parent = BadgePage

local HNameBox = Instance.new("TextBox")
HNameBox.Size = UDim2.new(1, -32, 0, 36)
HNameBox.Position = UDim2.new(0, 16, 0, 156)
HNameBox.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
HNameBox.Text = ""
HNameBox.PlaceholderText = "Введи любой текст над головой..."
HNameBox.TextColor3 = Color3.fromRGB(255, 255, 255)
HNameBox.Font = Enum.Font.Gotham
HNameBox.TextSize = 12
HNameBox.TextXAlignment = Enum.TextXAlignment.Left
HNameBox.Parent = BadgePage
Instance.new("UICorner", HNameBox).CornerRadius = UDim.new(0, 6)
Instance.new("UIPadding", HNameBox).PaddingLeft = UDim.new(0, 10)
App.UI.HNameBox = HNameBox

local HApplyBtn = Instance.new("TextButton")
HApplyBtn.Size = UDim2.new(0.65, -20, 0, 36)
HApplyBtn.Position = UDim2.new(0, 16, 0, 200)
HApplyBtn.BackgroundColor3 = Color3.fromRGB(35, 145, 80)
HApplyBtn.Text = "Установить над головой"
HApplyBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
HApplyBtn.Font = Enum.Font.GothamBold
HApplyBtn.TextSize = 12
HApplyBtn.Parent = BadgePage
Instance.new("UICorner", HApplyBtn).CornerRadius = UDim.new(0, 6)

local HResetBtn = Instance.new("TextButton")
HResetBtn.Size = UDim2.new(0.35, -20, 0, 36)
HResetBtn.Position = UDim2.new(0.65, 4, 0, 200)
HResetBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
HResetBtn.Text = "Сбросить"
HResetBtn.TextColor3 = Color3.fromRGB(220, 220, 230)
HResetBtn.Font = Enum.Font.GothamBold
HResetBtn.TextSize = 12
HResetBtn.Parent = BadgePage
Instance.new("UICorner", HResetBtn).CornerRadius = UDim.new(0, 6)

HApplyBtn.MouseButton1Click:Connect(function()
    if not App.Target then return end
    App.HeadNames[App.Target.UserId] = HNameBox.Text
end)

HResetBtn.MouseButton1Click:Connect(function()
    if not App.Target then return end
    App.HeadNames[App.Target.UserId] = nil
    HNameBox.Text = ""
end)
-- ==================== ВКЛАДКА OUTFITS ====================
local OutPage = App.UI.Pages.Outfits

local OTitle = Instance.new("TextLabel")
OTitle.Size = UDim2.new(1, -32, 0, 26)
OTitle.Position = UDim2.new(0, 16, 0, 14)
OTitle.BackgroundTransparency = 1
OTitle.Text = "Готовые и сохранённые образы (Outfits)"
OTitle.TextColor3 = Color3.fromRGB(240, 240, 245)
OTitle.Font = Enum.Font.GothamBold
OTitle.TextSize = 15
OTitle.TextXAlignment = Enum.TextXAlignment.Left
OTitle.Parent = OutPage

local OutNameBox = Instance.new("TextBox")
OutNameBox.Size = UDim2.new(0.7, -20, 0, 34)
OutNameBox.Position = UDim2.new(0, 16, 0, 48)
OutNameBox.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
OutNameBox.Text = ""
OutNameBox.PlaceholderText = "Название нового образа..."
OutNameBox.TextColor3 = Color3.fromRGB(255, 255, 255)
OutNameBox.Font = Enum.Font.Gotham
OutNameBox.TextSize = 12
OutNameBox.TextXAlignment = Enum.TextXAlignment.Left
OutNameBox.Parent = OutPage
Instance.new("UICorner", OutNameBox).CornerRadius = UDim.new(0, 6)
Instance.new("UIPadding", OutNameBox).PaddingLeft = UDim.new(0, 10)

local SaveOutBtn = Instance.new("TextButton")
SaveOutBtn.Size = UDim2.new(0.3, -16, 0, 34)
SaveOutBtn.Position = UDim2.new(0.7, 0, 0, 48)
SaveOutBtn.BackgroundColor3 = Color3.fromRGB(45, 105, 220)
SaveOutBtn.Text = "Сохранить"
SaveOutBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SaveOutBtn.Font = Enum.Font.GothamBold
SaveOutBtn.TextSize = 12
SaveOutBtn.Parent = OutPage
Instance.new("UICorner", SaveOutBtn).CornerRadius = UDim.new(0, 6)

local OutScroll = Instance.new("ScrollingFrame")
OutScroll.Size = UDim2.new(1, -32, 1, -98)
OutScroll.Position = UDim2.new(0, 16, 0, 90)
OutScroll.BackgroundTransparency = 1
OutScroll.ScrollBarThickness = 4
OutScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
OutScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
OutScroll.Parent = OutPage
local OutList = Instance.new("UIListLayout", OutScroll)
OutList.Padding = UDim.new(0, 8)

local function refreshOutfits()
    for _, v in ipairs(OutScroll:GetChildren()) do
        if v:IsA("Frame") then v:Destroy() end
    end
    for _, o in ipairs(App.Outfits) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -6, 0, 44)
        row.BackgroundColor3 = Color3.fromRGB(21, 21, 27)
        row.Parent = OutScroll
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -110, 1, 0)
        lbl.Position = UDim2.new(0, 14, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = o.Name .. "  (" .. #o.Items .. " items)"
        lbl.TextColor3 = Color3.fromRGB(235, 235, 242)
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 12
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = row

        local wearBtn = Instance.new("TextButton")
        wearBtn.Size = UDim2.new(0, 86, 0, 30)
        wearBtn.Position = UDim2.new(1, -94, 0.5, -15)
        wearBtn.BackgroundColor3 = Color3.fromRGB(35, 145, 80)
        wearBtn.Text = "Надеть"
        wearBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        wearBtn.Font = Enum.Font.GothamBold
        wearBtn.TextSize = 11
        wearBtn.Parent = row
        Instance.new("UICorner", wearBtn).CornerRadius = UDim.new(0, 6)

        wearBtn.MouseButton1Click:Connect(function()
            if not App.Target or not App.Target.Character then return end
            App.RegisterPlayer(App.Target)
            local st = App.Equipped[App.Target.UserId]
            st.Headless = false
            st.Korblox = false
            st.Assets = {}
            for _, v in ipairs(App.Target.Character:GetChildren()) do
                if v.Name:find("Larp_Item_", 1, true) then v:Destroy() end
            end
            for _, id in ipairs(o.Items) do
                if id == 134082579 then st.Headless = true
                elseif id == 139607718 then st.Korblox = true
                else st.Assets[id] = true end
            end
            App.SyncCatalog(App.Target)
            App.RefreshCatalogUI()
            App.UpdateLiveAvatar()
        end)
    end
end

SaveOutBtn.MouseButton1Click:Connect(function()
    if not App.Target then return end
    App.RegisterPlayer(App.Target)
    local st = App.Equipped[App.Target.UserId]
    local items = {}
    if st.Headless then table.insert(items, 134082579) end
    if st.Korblox then table.insert(items, 139607718) end
    for id, act in pairs(st.Assets) do
        if act then table.insert(items, id) end
    end
    local title = OutNameBox.Text ~= "" and OutNameBox.Text or ("Custom #" .. (#App.Outfits + 1))
    table.insert(App.Outfits, {Name = title, Items = items})
    OutNameBox.Text = ""
    refreshOutfits()
end)
refreshOutfits()

-- ==================== ВКЛАДКА PLAYERS ====================
local PlrPage = App.UI.Pages.Players

local PTitle = Instance.new("TextLabel")
PTitle.Size = UDim2.new(1, -32, 0, 26)
PTitle.Position = UDim2.new(0, 16, 0, 14)
PTitle.BackgroundTransparency = 1
PTitle.Text = "Выбор цели на сервере (применяется ко всем вкладкам)"
PTitle.TextColor3 = Color3.fromRGB(240, 240, 245)
PTitle.Font = Enum.Font.GothamBold
PTitle.TextSize = 14
PTitle.TextXAlignment = Enum.TextXAlignment.Left
PTitle.Parent = PlrPage

local PlrScroll = Instance.new("ScrollingFrame")
PlrScroll.Size = UDim2.new(1, -32, 1, -54)
PlrScroll.Position = UDim2.new(0, 16, 0, 46)
PlrScroll.BackgroundTransparency = 1
PlrScroll.ScrollBarThickness = 4
PlrScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
PlrScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
PlrScroll.Parent = PlrPage
local PlrList = Instance.new("UIListLayout", PlrScroll)
PlrList.Padding = UDim.new(0, 6)

local function refreshPlayersList()
    for _, v in ipairs(PlrScroll:GetChildren()) do
        if v:IsA("Frame") then v:Destroy() end
    end
    for _, p in ipairs(Players:GetPlayers()) do
        App.RegisterPlayer(p)
        local d = App.SpoofDB[p.UserId]
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -6, 0, 42)
        row.BackgroundColor3 = (App.Target == p) and Color3.fromRGB(30, 36, 52) or Color3.fromRGB(21, 21, 27)
        row.Parent = PlrScroll
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -110, 1, 0)
        lbl.Position = UDim2.new(0, 14, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = d.OrigDisplay .. " (@" .. d.OrigName .. ")" .. (p == me and " [Вы]" or "")
        lbl.TextColor3 = Color3.fromRGB(235, 235, 242)
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 12
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = row

        local selBtn = Instance.new("TextButton")
        selBtn.Size = UDim2.new(0, 86, 0, 28)
        selBtn.Position = UDim2.new(1, -94, 0.5, -14)
        selBtn.BackgroundColor3 = (App.Target == p) and Color3.fromRGB(45, 105, 220) or Color3.fromRGB(35, 35, 45)
        selBtn.Text = (App.Target == p) and "Выбран" or "Выбрать"
        selBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        selBtn.Font = Enum.Font.GothamBold
        selBtn.TextSize = 11
        selBtn.Parent = row
        Instance.new("UICorner", selBtn).CornerRadius = UDim.new(0, 6)

        selBtn.MouseButton1Click:Connect(function()
            App.Target = p
            local info = App.SpoofDB[p.UserId]
            App.UI.TargetNameLbl.Text = info.NewDisplay
            App.UI.TargetSubLbl.Text = (p == me) and "Target: Self" or ("Target: @" .. info.OrigName)
            App.UI.SDispBox.Text = info.NewDisplay
            App.UI.SUserBox.Text = info.NewName
            App.UI.SIdBox.Text = tostring(info.NewId)
            if App.UI.HNameBox then
                App.UI.HNameBox.Text = App.HeadNames[p.UserId] or ""
            end
            App.RefreshCatalogUI()
            App.UpdateLiveAvatar()
            refreshPlayersList()
        end)
    end
end

Players.PlayerAdded:Connect(refreshPlayersList)
Players.PlayerRemoving:Connect(function(p)
    if App.Target == p then App.Target = me end
    task.wait(0.1)
    refreshPlayersList()
end)

refreshPlayersList()
App.UpdateLiveAvatar()

-- Скрытие / открытие всего хаба на RightShift
UIS.InputBegan:Connect(function(input, gp)
    if not gp and input.KeyCode == Enum.KeyCode.RightShift then
        App.UI.Main.Visible = not App.UI.Main.Visible
    end
end)
