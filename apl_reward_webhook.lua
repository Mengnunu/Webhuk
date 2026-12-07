--// Anime Pixel Legends - Reward-Only Webhook (main)
--// Webhook & whitelist remote dikirim oleh loader lewat getgenv().__WLCFG
local cfg = (getgenv and getgenv().__WLCFG) or {}
if getgenv then getgenv().__WLCFG = nil end

local WEBHOOK   = cfg.WebhookURL or ""
local BOT       = cfg.BotName or "APL Reward Bot"
local NAME      = cfg.Name or "APL Reward Webhook"
local REMOTES   = cfg.Remotes or {}
local DEDUPE_S  = cfg.DedupeSeconds or 5
local discovery = cfg.Discovery == true
local afkOn     = cfg.AntiAFK ~= false
local stopped   = false

local Players     = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local CoreGui     = game:GetService("CoreGui")
local RS          = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local player      = Players.LocalPlayer

local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

local GREEN = Color3.fromRGB(80, 220, 120)
local RED   = Color3.fromRGB(240, 80, 80)
local BLUE  = Color3.fromRGB(88, 101, 242)
local GRAY  = Color3.fromRGB(60, 60, 70)
local WHITE = Color3.new(1, 1, 1)

local CATS = { "Gems", "Ore", "Crest", "Characters", "Gear", "Pets", "Other" }
local catOn = {}
for _, c in ipairs(CATS) do catOn[c] = true end

--// forward declare UI
local logLabel, logScroll, statusLbl

local logLines = {}
local function addLog(msg)
	table.insert(logLines, os.date("%H:%M:%S") .. "  " .. msg)
	while #logLines > 60 do table.remove(logLines, 1) end
	if logLabel then
		logLabel.Text = table.concat(logLines, "\n")
		task.defer(function()
			if logScroll then logScroll.CanvasPosition = Vector2.new(0, 100000) end
		end)
	end
end

local function setStatus(text, color)
	if statusLbl then
		statusLbl.Text = text
		statusLbl.TextColor3 = color
	end
end

--// Helper
local function commas(n)
	local s = tostring(n)
	local sign, int, frac = s:match("^(%-?)(%d+)(%.?%d*)$")
	if not int then return s end
	int = int:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if int:sub(1, 1) == "," then int = int:sub(2) end
	return sign .. int .. frac
end

local function fmt(v)
	if type(v) == "number" then return commas(v) end
	return tostring(v)
end

local function classify(name, forced)
	local l = tostring(name):lower()
	if l:find("%f[%a]gems?%f[%A]") then return "Gems" end
	if l:find("%f[%a]ore%f[%A]") then return "Ore" end
	if l:find("crest", 1, true) then return "Crest" end
	for _, c in ipairs(CATS) do
		if forced == c then return c end
	end
	return "Other"
end

local function validWebhook(u)
	if type(u) ~= "string" then return false end
	return u:find("^https://discord%.com/api/webhooks/%d+/") ~= nil
		or u:find("^https://discordapp%.com/api/webhooks/%d+/") ~= nil
end

local function friendly(code)
	if code == 400 then return "Payload ditolak (400)" end
	if code == 401 or code == 403 then return "Webhook tidak valid (" .. code .. ")" end
	if code == 404 then return "Webhook tidak ditemukan/dihapus (404)" end
	if code == 429 then return "Rate limit, tunggu sebentar (429)" end
	return "HTTP " .. tostring(code)
end

--// Anti-AFK (dikontrol tombol)
local afkConn = player.Idled:Connect(function()
	if stopped or not afkOn then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
	addLog("🕒 Anti AFK: sesi dijaga")
end)

--// Kirim ke Discord
local function post(embed)
	if not httpRequest then return false, "Executor tanpa HTTP request" end
	if not validWebhook(WEBHOOK) then return false, "Webhook URL belum valid" end
	local ok, res = pcall(httpRequest, {
		Url = WEBHOOK,
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = HttpService:JSONEncode({ username = BOT, embeds = { embed } }),
	})
	if not ok then return false, "Request gagal" end
	local code = tonumber(res and (res.StatusCode or res.Status))
	if code and (code < 200 or code >= 300) then return false, friendly(code) end
	return true, "OK"
end

local function stat(n)
	local ls = player:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(n)
	if v and v:IsA("ValueBase") then return v.Value end
	return player:GetAttribute(n)
end

local function buildEmbed(r, isTest)
	local rew = "```\nCategory : " .. r.category
		.. "\nReward   : " .. r.name
		.. "\nAmount   : " .. (r.amount and commas(r.amount) or "1")
	if r.rarity and r.rarity ~= "" then rew = rew .. "\nRarity   : " .. r.rarity end
	rew = rew .. "\n```"

	local fields = {
		{ name = "👤 PLAYER", value = "```\nUsername     : " .. player.Name
			.. "\nDisplay Name : " .. player.DisplayName .. "\n```" },
		{ name = "🎁 REWARD DETECTED", value = rew },
	}

	local lvl, gems = stat("Level"), stat("Gems")
	if lvl ~= nil or gems ~= nil then
		local s = "```\n"
		if lvl ~= nil then s = s .. "Level : " .. fmt(lvl) .. "\n" end
		if gems ~= nil then s = s .. "Gems  : " .. fmt(gems) .. "\n" end
		table.insert(fields, { name = "📊 PLAYER STATS", value = s .. "```" })
	end

	local server = "**Game:** Anime Pixel Legends\n**Players:** "
		.. #Players:GetPlayers() .. "/" .. Players.MaxPlayers
	if game.JobId ~= "" then server = server .. "\n`" .. game.JobId .. "`" end
	table.insert(fields, { name = "🌍 SERVER", value = server })

	return {
		title = "📡 ANIME PIXEL LEGENDS REPORT",
		description = isTest and "🧪 **TEST** — bukan reward asli" or nil,
		color = isTest and 0xF1C40F or 0x2ECC71,
		fields = fields,
		footer = { text = NAME },
		timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
	}
end

--// Pipeline reward: duplikat → filter → kirim
local seen = {}
local function deliver(r, isTest)
	if stopped then return end
	if not catOn[r.category] then r.category = "Other" end

	if not isTest then
		local now = os.clock()
		for k, t in pairs(seen) do
			if now - t > DEDUPE_S then seen[k] = nil end
		end
		if seen[r.sig] then
			addLog("↩ duplikat diabaikan: " .. r.name)
			return
		end
		seen[r.sig] = now
	end

	if not catOn[r.category] then
		addLog("⛔ " .. r.category .. " OFF: " .. r.name)
		return
	end

	task.spawn(function()
		local ok, msg = post(buildEmbed(r, isTest))
		if ok then
			addLog("✅ terkirim: " .. r.category .. " · " .. r.name .. " ×" .. tostring(r.amount or 1))
			setStatus("Status: terhubung ✅", GREEN)
		else
			addLog("❌ gagal kirim: " .. tostring(msg))
			setStatus("Status: error — " .. tostring(msg), RED)
		end
	end)
end

--// Parser payload bawaan (heuristik generik, bisa diganti Parse custom per remote)
local NAME_KEYS = { "Name", "name", "Item", "item", "ItemName", "Reward", "reward" }
local AMT_KEYS  = { "Amount", "amount", "Count", "count", "Quantity", "quantity" }
local RAR_KEYS  = { "Rarity", "rarity", "Tier", "tier" }

local function pick(t, keys)
	for _, k in ipairs(keys) do
		local v = t[k]
		if v ~= nil then return v end
	end
end

local function defaultParse(...)
	local args = table.pack(...)
	local out = {}

	if type(args[1]) == "string" and type(args[2]) == "number" then
		out[1] = { name = args[1], amount = args[2] }
		return out
	end

	local function walk(v, depth)
		if type(v) ~= "table" or depth > 3 then return end
		local n = pick(v, NAME_KEYS)
		if type(n) == "string" then
			local rr = pick(v, RAR_KEYS)
			out[#out + 1] = {
				name = n,
				amount = tonumber(pick(v, AMT_KEYS)) or 1,
				rarity = type(rr) == "string" and rr or nil,
			}
		else
			for k, val in pairs(v) do
				if type(val) == "number" and type(k) == "string" and classify(k) ~= "Other" then
					out[#out + 1] = { name = k, amount = val }
				elseif type(val) == "table" then
					walk(val, depth + 1)
				end
			end
		end
	end

	for i = 1, args.n do walk(args[i], 1) end
	return out
end

--// Preview payload (untuk Discovery, hanya log lokal)
local function preview(v, depth)
	depth = depth or 0
	local t = typeof(v)
	if t == "string" then return '"' .. v:sub(1, 24) .. '"' end
	if t == "number" or t == "boolean" or t == "nil" then return tostring(v) end
	if t == "Instance" then return v.Name end
	if t == "table" and depth < 2 then
		local parts, n = {}, 0
		for k, val in pairs(v) do
			n = n + 1
			if n > 6 then parts[#parts + 1] = "..."; break end
			parts[#parts + 1] = tostring(k) .. "=" .. preview(val, depth + 1)
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return t
end

local function previewArgs(...)
	local a = table.pack(...)
	local p = {}
	for i = 1, math.min(a.n, 4) do p[i] = preview(a[i]) end
	return table.concat(p, " | "):sub(1, 140)
end

--// Handler RemoteEvent
local lastD = {}
local function onRemote(remote, ...)
	if stopped then return end
	local rname = remote.Name

	if discovery then
		local now = os.clock()
		if not lastD[rname] or now - lastD[rname] > 2 then
			lastD[rname] = now
			addLog("[D] " .. rname .. " → " .. previewArgs(...))
		end
	end

	local rc = REMOTES[rname]
	if not rc then return end

	local ok, list = pcall(rc.Parse or defaultParse, ...)
	if not ok or type(list) ~= "table" or #list == 0 then
		addLog("❔ " .. rname .. ": payload tidak dikenali, tidak dikirim")
		return
	end

	for _, it in ipairs(list) do
		if type(it) == "table" and it.name ~= nil then
			local name = tostring(it.name)
			local r = {
				name = name,
				amount = tonumber(it.amount),
				rarity = (type(it.rarity) == "string" and it.rarity ~= "") and it.rarity or nil,
				category = classify(name, it.category or rc.Category),
			}
			r.sig = rname .. "|" .. name .. "|" .. tostring(r.amount)
			deliver(r, false)
		end
	end
end

--// Dashboard
pcall(function()
	local old = ((gethui and gethui()) or CoreGui):FindFirstChild("APLRewardUI")
	if old then old:Destroy() end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "APLRewardUI"
gui.ResetOnSpawn = false
pcall(function() gui.Parent = (gethui and gethui()) or CoreGui end)
if not gui.Parent then gui.Parent = player:WaitForChild("PlayerGui") end

local function mk(class, parent, props)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local function btn(parent, text, pos, size, color)
	local b = mk("TextButton", parent, {
		Text = text, Position = pos, Size = size, BackgroundColor3 = color,
		TextColor3 = WHITE, Font = Enum.Font.GothamBold, TextSize = 11,
	})
	mk("UICorner", b, { CornerRadius = UDim.new(0, 6) })
	return b
end

local FULL, MINI = UDim2.new(0, 270, 0, 408), UDim2.new(0, 270, 0, 28)

local frame = mk("Frame", gui, {
	Size = FULL, Position = UDim2.new(0, 10, 0.12, 0),
	BackgroundColor3 = Color3.fromRGB(30, 30, 35), BorderSizePixel = 0,
	Active = true, Draggable = true, ClipsDescendants = true,
})
mk("UICorner", frame, { CornerRadius = UDim.new(0, 8) })

mk("TextLabel", frame, {
	Size = UDim2.new(1, -76, 0, 28), Position = UDim2.new(0, 8, 0, 0),
	BackgroundTransparency = 1, Text = NAME, TextColor3 = WHITE,
	Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
})

local miniBtn  = btn(frame, "–", UDim2.new(1, -66, 0, 3), UDim2.new(0, 28, 0, 22), GRAY)
local closeBtn = btn(frame, "✕", UDim2.new(1, -34, 0, 3), UDim2.new(0, 28, 0, 22), Color3.fromRGB(150, 60, 60))

local body = mk("Frame", frame, {
	Size = UDim2.new(1, 0, 1, -28), Position = UDim2.new(0, 0, 0, 28),
	BackgroundTransparency = 1,
})

statusLbl = mk("TextLabel", body, {
	Size = UDim2.new(1, -16, 0, 16), Position = UDim2.new(0, 8, 0, 2),
	BackgroundTransparency = 1, Text = "", TextColor3 = WHITE,
	Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
})

local urlBox = mk("TextBox", body, {
	Size = UDim2.new(1, -20, 0, 24), Position = UDim2.new(0, 10, 0, 20),
	BackgroundColor3 = Color3.fromRGB(45, 45, 52), TextColor3 = WHITE,
	PlaceholderText = validWebhook(WEBHOOK) and "Webhook: terisi dari loader" or "Paste Webhook URL di sini",
	PlaceholderColor3 = Color3.fromRGB(140, 140, 150), Text = "", ClearTextOnFocus = false,
	Font = Enum.Font.Gotham, TextSize = 11,
})
mk("UICorner", urlBox, { CornerRadius = UDim.new(0, 6) })

local testBtn = btn(body, "Test Webhook", UDim2.new(0, 10, 0, 48), UDim2.new(1, -20, 0, 24), BLUE)
local enAll   = btn(body, "Enable All", UDim2.new(0, 10, 0, 76), UDim2.new(0.5, -15, 0, 24), Color3.fromRGB(40, 140, 80))
local disAll  = btn(body, "Disable All", UDim2.new(0.5, 5, 0, 76), UDim2.new(0.5, -15, 0, 24), Color3.fromRGB(150, 60, 60))

local catBtns = {}
local function refreshCats()
	for _, c in ipairs(CATS) do
		local on = catOn[c]
		catBtns[c].Text = (on and "✔ " or "✖ ") .. c
		catBtns[c].BackgroundColor3 = on and Color3.fromRGB(40, 140, 80) or GRAY
	end
end

for i, c in ipairs(CATS) do
	local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
	local b = btn(body, "", UDim2.new(col * 0.5, col == 0 and 10 or 5, 0, 104 + row * 28),
		UDim2.new(0.5, -15, 0, 24), GRAY)
	catBtns[c] = b
	b.MouseButton1Click:Connect(function()
		catOn[c] = not catOn[c]
		refreshCats()
	end)
end
refreshCats()

enAll.MouseButton1Click:Connect(function()
	for _, c in ipairs(CATS) do catOn[c] = true end
	refreshCats()
end)
disAll.MouseButton1Click:Connect(function()
	for _, c in ipairs(CATS) do catOn[c] = false end
	refreshCats()
end)

-- Baris Discovery (kiri) dan Anti AFK (kanan)
local discBtn = btn(body, "", UDim2.new(0, 10, 0, 218), UDim2.new(0.5, -15, 0, 24), GRAY)
local afkBtn  = btn(body, "", UDim2.new(0.5, 5, 0, 218), UDim2.new(0.5, -15, 0, 24), GRAY)

local function refreshToggles()
	discBtn.Text = discovery and "Discovery: ON" or "Discovery: OFF"
	discBtn.BackgroundColor3 = discovery and Color3.fromRGB(180, 120, 30) or GRAY
	afkBtn.Text = afkOn and "Anti AFK: ON" or "Anti AFK: OFF"
	afkBtn.BackgroundColor3 = afkOn and Color3.fromRGB(40, 140, 80) or GRAY
end
refreshToggles()

discBtn.MouseButton1Click:Connect(function()
	discovery = not discovery
	refreshToggles()
end)
afkBtn.MouseButton1Click:Connect(function()
	afkOn = not afkOn
	refreshToggles()
	addLog("Anti AFK " .. (afkOn and "ON" or "OFF"))
end)

mk("TextLabel", body, {
	Size = UDim2.new(1, -70, 0, 14), Position = UDim2.new(0, 10, 0, 248),
	BackgroundTransparency = 1, Text = "NOTIFICATION LOG",
	TextColor3 = Color3.fromRGB(150, 150, 165), Font = Enum.Font.GothamBold,
	TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
})
local copyBtn = btn(body, "Copy", UDim2.new(1, -56, 0, 246), UDim2.new(0, 46, 0, 16), GRAY)
copyBtn.TextSize = 10

logScroll = mk("ScrollingFrame", body, {
	Size = UDim2.new(1, -20, 0, 110), Position = UDim2.new(0, 10, 0, 266),
	BackgroundColor3 = Color3.fromRGB(20, 20, 24), BorderSizePixel = 0,
	ScrollBarThickness = 4, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
})
mk("UICorner", logScroll, { CornerRadius = UDim.new(0, 6) })
logLabel = mk("TextLabel", logScroll, {
	Size = UDim2.new(1, -6, 0, 0), Position = UDim2.new(0, 3, 0, 2),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = "",
	TextColor3 = Color3.fromRGB(210, 210, 220), Font = Enum.Font.Code, TextSize = 10,
	TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
})

copyBtn.MouseButton1Click:Connect(function()
	if setclipboard then
		pcall(setclipboard, table.concat(logLines, "\n"))
		copyBtn.Text = "OK"
		task.delay(1.5, function() copyBtn.Text = "Copy" end)
	end
end)

local minimized = false
miniBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	frame.Size = minimized and MINI or FULL
	miniBtn.Text = minimized and "+" or "–"
end)

closeBtn.MouseButton1Click:Connect(function()
	stopped = true
	if afkConn then afkConn:Disconnect() end
	if getgenv then getgenv().APL_TestReward = nil end
	gui:Destroy()
end)

urlBox.FocusLost:Connect(function()
	local t = urlBox.Text:gsub("%s+", "")
	urlBox.Text = ""
	if t == "" then return end
	if validWebhook(t) then
		WEBHOOK = t
		urlBox.PlaceholderText = "Webhook: tersimpan (memori)"
		setStatus("Status: webhook diatur, belum dites", WHITE)
		addLog("Webhook URL diperbarui (hanya di memori)")
	else
		addLog("⚠ Format webhook URL tidak valid")
	end
end)

local testing = false
testBtn.MouseButton1Click:Connect(function()
	if testing then return end
	testing = true
	setStatus("Status: mengirim tes...", WHITE)
	task.spawn(function()
		local r = { category = "Other", name = "Test Reward", amount = 1, rarity = "Test" }
		local ok, msg = post(buildEmbed(r, true))
		if ok then
			setStatus("Status: terhubung ✅", GREEN)
			addLog("✅ Test webhook berhasil")
		else
			setStatus("Status: error — " .. tostring(msg), RED)
			addLog("❌ Test webhook gagal: " .. tostring(msg))
		end
		testing = false
	end)
end)

if validWebhook(WEBHOOK) then
	setStatus("Status: webhook diatur, belum dites", WHITE)
else
	setStatus("Status: webhook belum diisi", RED)
end

--// Hook RemoteEvent (aksi hanya untuk whitelist; Discovery = log lokal)
local hooked = {}
local function hook(inst)
	if stopped or hooked[inst] then return end
	if inst.ClassName == "RemoteEvent" or inst.ClassName == "UnreliableRemoteEvent" then
		hooked[inst] = true
		inst.OnClientEvent:Connect(function(...)
			pcall(onRemote, inst, ...)
		end)
	end
end
for _, d in ipairs(RS:GetDescendants()) do hook(d) end
RS.DescendantAdded:Connect(hook)

--// Helper test: lewat pipeline & filter yang sama, ditandai TEST di embed
if getgenv then
	getgenv().APL_TestReward = function(category, name, amount, rarity)
		deliver({
			category = category or "Other", name = name or "Test Reward",
			amount = amount or 1, rarity = rarity, sig = "test" .. os.clock(),
		}, true)
	end
end

local n = 0
for _ in pairs(REMOTES) do n = n + 1 end
addLog("Siap. Remote whitelist: " .. n .. (n == 0 and " (kosong, nyalakan Discovery)" or ""))
