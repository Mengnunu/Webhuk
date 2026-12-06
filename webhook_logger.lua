--// Webhook Logger (main) - tidak berisi webhook, config dikirim oleh loader
local cfg = (getgenv and getgenv().__WLCFG) or {}
if getgenv then getgenv().__WLCFG = nil end

local WEBHOOK = cfg.WebhookURL or ""
local BOT     = cfg.BotName or "Script Logger"
local COLOR   = cfg.EmbedColor or 0x5865F2
local NAME    = cfg.Name or "Webhook Logger"

local Players            = game:GetService("Players")
local HttpService        = game:GetService("HttpService")
local CoreGui            = game:GetService("CoreGui")
local MarketplaceService = game:GetService("MarketplaceService")
local VirtualUser        = game:GetService("VirtualUser")

local player  = Players.LocalPlayer
local enabled = true
local afkOn   = cfg.AntiAFK ~= false

local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

local function getGameName()
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfo(game.PlaceId)
	end)
	return (ok and info and info.Name) or "Unknown"
end

local function friendly(code)
	if code == 400 then return "Payload ditolak (400)" end
	if code == 401 or code == 403 then return "Webhook tidak valid (" .. code .. ")" end
	if code == 404 then return "Webhook tidak ditemukan/dihapus (404)" end
	if code == 429 then return "Rate limit, tunggu sebentar (429)" end
	return "HTTP " .. tostring(code)
end

-- force=true: abaikan toggle (dipakai tombol test)
local function sendLog(title, desc, force)
	if not enabled and not force then return false, "Logger OFF" end
	if not httpRequest then return false, "Executor tanpa HTTP request" end
	if not (WEBHOOK:find("^https://discord%.com/api/webhooks/")
		or WEBHOOK:find("^https://discordapp%.com/api/webhooks/")) then
		return false, "Webhook URL belum diisi / tidak valid"
	end

	local payload = {
		username = BOT,
		embeds = {{
			title = title,
			description = desc,
			color = COLOR,
			fields = {
				{ name = "Username",     value = "`" .. player.Name .. "`", inline = true },
				{ name = "Display Name", value = "`" .. player.DisplayName .. "`", inline = true },
				{ name = "User ID",      value = "`" .. tostring(player.UserId) .. "`", inline = true },
				{ name = "Game",         value = getGameName(), inline = false },
				{ name = "Place ID",     value = "`" .. tostring(game.PlaceId) .. "`", inline = true },
			},
			footer = { text = NAME },
			timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
		}},
	}

	local ok, res = pcall(function()
		return httpRequest({
			Url = WEBHOOK,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode(payload),
		})
	end)
	if not ok then return false, "Request gagal" end

	local code = res and (res.StatusCode or res.Status)
	if code and (code < 200 or code >= 300) then
		return false, friendly(code)
	end
	return true, "OK"
end

--// UI
pcall(function()
	local old = ((gethui and gethui()) or CoreGui):FindFirstChild("WebhookLoggerUI")
	if old then old:Destroy() end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "WebhookLoggerUI"
gui.ResetOnSpawn = false
pcall(function() gui.Parent = (gethui and gethui()) or CoreGui end)
if not gui.Parent then gui.Parent = player:WaitForChild("PlayerGui") end

local GREEN = Color3.fromRGB(80, 220, 120)
local RED   = Color3.fromRGB(240, 80, 80)
local BLUE  = Color3.fromRGB(88, 101, 242)
local GRAY  = Color3.fromRGB(60, 60, 70)

local FULL, MINI = UDim2.new(0, 210, 0, 180), UDim2.new(0, 210, 0, 28)

local frame = Instance.new("Frame", gui)
frame.Size = FULL
frame.Position = UDim2.new(0, 20, 0.35, 0)
frame.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.ClipsDescendants = true
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

local titleLbl = Instance.new("TextLabel", frame)
titleLbl.Size = UDim2.new(1, -40, 0, 28)
titleLbl.Position = UDim2.new(0, 8, 0, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = NAME
titleLbl.TextColor3 = Color3.new(1, 1, 1)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 14
titleLbl.TextXAlignment = Enum.TextXAlignment.Left

local miniBtn = Instance.new("TextButton", frame)
miniBtn.Size = UDim2.new(0, 28, 0, 22)
miniBtn.Position = UDim2.new(1, -34, 0, 3)
miniBtn.BackgroundColor3 = GRAY
miniBtn.Text = "–"
miniBtn.TextColor3 = Color3.new(1, 1, 1)
miniBtn.Font = Enum.Font.GothamBold
miniBtn.TextSize = 16
Instance.new("UICorner", miniBtn).CornerRadius = UDim.new(0, 6)

local body = Instance.new("Frame", frame)
body.Size = UDim2.new(1, 0, 1, -28)
body.Position = UDim2.new(0, 0, 0, 28)
body.BackgroundTransparency = 1

local function header(text, y)
	local l = Instance.new("TextLabel", body)
	l.Size = UDim2.new(1, -16, 0, 14)
	l.Position = UDim2.new(0, 8, 0, y)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = Color3.fromRGB(150, 150, 165)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 10
	l.TextXAlignment = Enum.TextXAlignment.Left
	return l
end

local function button(text, y, color)
	local b = Instance.new("TextButton", body)
	b.Size = UDim2.new(1, -20, 0, 26)
	b.Position = UDim2.new(0, 10, 0, y)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

-- Bagian atas: WEBHOOK
header("WEBHOOK", 2)
local status = Instance.new("TextLabel", body)
status.Size = UDim2.new(1, -16, 0, 26)
status.Position = UDim2.new(0, 8, 0, 16)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 11
status.TextWrapped = true
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextYAlignment = Enum.TextYAlignment.Top

local toggle = button("Toggle Logger", 44, BLUE)
local test   = button("Test Webhook", 74, GRAY)

-- Bagian bawah: ANTI AFK
header("ANTI AFK", 106)
local afkBtn = button("", 122, GRAY)

local function refreshUI()
	status.Text = enabled and "Logger: ON" or "Logger: OFF"
	status.TextColor3 = enabled and GREEN or RED
	afkBtn.Text = afkOn and "Anti AFK: ON" or "Anti AFK: OFF"
	afkBtn.BackgroundColor3 = afkOn and Color3.fromRGB(40, 140, 80) or GRAY
end
refreshUI()

local minimized = false
miniBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	frame.Size = minimized and MINI or FULL
	miniBtn.Text = minimized and "+" or "–"
end)

toggle.MouseButton1Click:Connect(function()
	enabled = not enabled
	refreshUI()
end)

afkBtn.MouseButton1Click:Connect(function()
	afkOn = not afkOn
	refreshUI()
end)

local testing = false
test.MouseButton1Click:Connect(function()
	if testing then return end
	testing = true
	status.TextColor3 = Color3.new(1, 1, 1)
	status.Text = "Mengirim tes..."
	local ok, msg = sendLog("🧪 Test Webhook", "Tes manual dari tombol UI.", true)
	status.TextColor3 = ok and GREEN or RED
	status.Text = ok and "✅ Webhook jalan" or ("❌ " .. msg)
	task.delay(4, function() testing = false; refreshUI() end)
end)

--// Anti-AFK (dikontrol tombol)
player.Idled:Connect(function()
	if not afkOn then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end)

--// Reward detector (generik, best-effort)
local TRIGGERS = { "victory", "reward", "stage clear", "cleared", "completed", "defeated" }
local lastSig, lastSent = "", 0

local function clean(s)
	s = s:gsub("<[^>]+>", "")
	s = s:gsub("^%s+", "")
	s = s:gsub("%s+$", "")
	return s
end

local function isShown(obj)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local cur = obj
	while cur and cur ~= pg do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		if cur:IsA("ScreenGui") and not cur.Enabled then return false end
		cur = cur.Parent
	end
	return true
end

local function guessMode(text)
	text = text:lower()
	if text:find("boss rush") then return "Boss Rush" end
	if text:find("raid") then return "Raid" end
	if text:find("story") then return "Story" end
	return "Unknown"
end

local function scanRewards()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("TextLabel") and not d:IsDescendantOf(gui) then
			local txt = clean(d.Text):lower()
			if #txt > 0 and #txt <= 40 then
				for _, k in ipairs(TRIGGERS) do
					if txt:find(k, 1, true) and isShown(d) then
						local root = d:FindFirstAncestorOfClass("ScreenGui")
						if not root then return end
						local lines, seen = {}, {}
						for _, t in ipairs(root:GetDescendants()) do
							if t:IsA("TextLabel") and isShown(t) then
								local s = clean(t.Text)
								if s ~= "" and not seen[s] then
									seen[s] = true
									table.insert(lines, s)
								end
							end
						end
						local text = table.concat(lines, "\n")
						if text == lastSig and os.clock() - lastSent < 60 then return end
						lastSig, lastSent = text, os.clock()
						sendLog("🏆 Reward: " .. guessMode(text), text:sub(1, 1500))
						return
					end
				end
			end
		end
	end
end

task.spawn(function()
	while task.wait(3) do pcall(scanRewards) end
end)

--// Notifikasi saat script dijalankan
if cfg.LogOnStart ~= false then
	task.spawn(function()
		local ok, msg = sendLog("✅ Script Dijalankan", "Script berhasil dieksekusi.")
		if not ok then warn("[Logger] " .. tostring(msg)) end
	end)
end
