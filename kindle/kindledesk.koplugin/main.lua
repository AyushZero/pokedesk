local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InputContainer = require("ui/widget/container/inputcontainer")
local ImageWidget = require("ui/widget/imagewidget")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local GestureRange = require("ui/gesturerange")
local Geom = require("ui/geometry")
local Screen = require("device").screen

local BASE = "/mnt/us/kindle-desk/"
local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function exists(path)
    local f = io.open(path, "rb")
    if not f then return false end
    local valid = f:read(8) == "\137PNG\r\n\26\n"
    f:close()
    return valid
end

local function download()
    local f = io.open(BASE .. "server-url.txt", "r")
    if not f then return false, "Missing server-url.txt" end
    local url = (f:read("*l") or ""):gsub("\r", "")
    f:close()
    if not url:match("^https?://") then return false, "Invalid dashboard URL" end
    local tmp = BASE .. "plugin-download.png"
    os.remove(tmp)
    local result = os.execute("curl -fsS --connect-timeout 4 --max-time 12 --max-filesize 4000000 -o "
        .. quote(tmp) .. " " .. quote(url) .. " 2>>" .. quote(BASE .. "dashboard.log"))
    if (result == 0 or result == true) and exists(tmp) then
        local ok = os.rename(tmp, BASE .. "dashboard.png")
        if ok then return true end
    end
    os.remove(tmp)
    return false, "Cannot refresh. Check Wi-Fi and the PC server."
end

local Dashboard = InputContainer:extend{ modal = true, covers_fullscreen = true }
function Dashboard:init()
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.ges_events = {
        Close = { GestureRange:new{ ges = "tap", range = self.dimen } },
        Refresh = { GestureRange:new{ ges = "hold", range = self.dimen } },
    }
    self.key_events = { Close = { { "Back" } } }
    self:replaceImage()
    self.tick = function()
        if self.closed then return end
        self:onRefresh()
        if not self.closed then UIManager:scheduleIn(300, self.tick) end
    end
    UIManager:scheduleIn(300, self.tick)
end

function Dashboard:replaceImage()
    if self[1] then self[1]:free() end
    self[1] = ImageWidget:new{
        file = BASE .. "dashboard.png", file_do_cache = false,
        width = self.dimen.w, height = self.dimen.h,
    }
    UIManager:setDirty(self, "full")
end

function Dashboard:onRefresh()
    local ok, message = download()
    if ok then
        self:replaceImage()
    else
        UIManager:show(InfoMessage:new{ text = message .. " Showing the previous image.", timeout = 4 })
    end
    return true
end

function Dashboard:onClose()
    UIManager:close(self)
    return true
end

function Dashboard:onCloseWidget()
    self.closed = true
    UIManager:unschedule(self.tick)
    if self[1] then self[1]:free(); self[1] = nil end
    UIManager:setDirty(nil, "full")
end

local KindleDesk = WidgetContainer:extend{ name = "kindledesk", is_doc_only = false }
function KindleDesk:init()
    self.ui.menu:registerToMainMenu(self)
end

function KindleDesk:addToMainMenu(menu_items)
    menu_items.kindle_desk = {
        text = "Kindle Desk",
        sorting_hint = "tools",
        callback = function()
            local ok, message = download()
            if not ok and not exists(BASE .. "dashboard.png") then
                UIManager:show(InfoMessage:new{ text = message })
                return
            end
            UIManager:show(Dashboard:new{})
            if not ok then
                UIManager:show(InfoMessage:new{ text = message .. " Showing cached dashboard.", timeout = 4 })
            end
        end,
    }
end

return KindleDesk
