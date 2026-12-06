--// Webhook Logger (main) - tidak berisi webhook, config dikirim oleh loader
local cfg = (getgenv and getgenv().__WLCFG) or {}
if getgenv then getgenv().__WLCFG = nil end -- hapus jejak config

local WEBHOOK = cfg.WebhookURL or ""
local BOT     = cfg.BotName or "Script Logger"
local COLOR   = cfg.EmbedColor or 0x5865F2

local Players            = game:GetService("Players")
local HttpService        = game:GetService("HttpService")
local CoreGui            = game:GetService("CoreGui")
local MarketplaceService = game:GetService("MarketplaceService")

local player  = Players.LocalPlayer
local enabled = true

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
			footer = { text = "Delta Executor Logger" },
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

local frame = Instance.new("Frame", gui)
frame.Size = UDim2.new(0, 210, 0, 134)
frame.Position = UDim2.new(0, 20, 0.4, 0)
frame.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

local function label(text, y, h, size, font)
	local l = Instance.new("TextLabel", frame)
	l.Size = UDim2.new(1, -10, 0, h)
	l.Position = UDim2.new(0, 5, 0, y)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Font = font or Enum.Font.Gotham
	l.TextSize = size
	l.TextWrapped = true
	return l
end

local function button(text, y, color)
	local b = Instance.new("TextButton", frame)
	b.Size = UDim2.new(1, -20, 0, 28)
	b.Position = UDim2.new(0, 10, 0, y)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

label("Webhook Logger", 0, 26, 14, Enum.Font.GothamBold)
local status = label("", 26, 32, 11)
local toggle = button("Toggle Logger", 62, Color3.fromRGB(88, 101, 242))
local test   = button("Test Webhook", 96, Color3.fromRGB(60, 60, 70))

local function refreshUI()
	status.Text = enabled and "Status: ON" or "Status: OFF"
	status.TextColor3 = enabled and Color3.fromRGB(80, 220, 120) or Color3.fromRGB(240, 80, 80)
end
refreshUI()

toggle.MouseButton1Click:Connect(function()
	enabled = not enabled
	refreshUI()
end)

local testing = false
test.MouseButton1Click:Connect(function()
	if testing then return end
	testing = true
	status.TextColor3 = Color3.new(1, 1, 1)
	status.Text = "Mengirim tes..."
	local ok, msg = sendLog("🧪 Test Webhook", "Tes manual dari tombol UI.", true)
	status.TextColor3 = ok and Color3.fromRGB(80, 220, 120) or Color3.fromRGB(240, 80, 80)
	status.Text = ok and "✅ Webhook jalan" or ("❌ " .. msg)
	task.delay(4, function() testing = false; refreshUI() end)
end)

if cfg.LogOnStart ~= false then
	task.spawn(function()
		local ok, msg = sendLog("✅ Script Dijalankan", "Script berhasil dieksekusi.")
		if not ok then warn("[Logger] " .. tostring(msg)) end
	end)
end
