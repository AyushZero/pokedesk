local WidgetContainer = require('ui/widget/container/widgetcontainer')
local InputContainer = require('ui/widget/container/inputcontainer')
local FrameContainer = require('ui/widget/container/framecontainer')
local VerticalGroup = require('ui/widget/verticalgroup')
local HorizontalGroup = require('ui/widget/horizontalgroup')
local HorizontalSpan = require('ui/widget/horizontalspan')
local CenterContainer = require('ui/widget/container/centercontainer')
local ImageWidget = require('ui/widget/imagewidget')
local LineWidget = require('ui/widget/linewidget')
local VerticalSpan = require('ui/widget/verticalspan')
local TextWidget = require('ui/widget/textwidget')
local TextBoxWidget = require('ui/widget/textboxwidget')
local ButtonTable = require('ui/widget/buttontable')
local InputDialog = require('ui/widget/inputdialog')
local ConfirmBox = require('ui/widget/confirmbox')
local InfoMessage = require('ui/widget/infomessage')
local UIManager = require('ui/uimanager')
local Font = require('ui/font')
local Geom = require('ui/geometry')
local GestureRange = require('ui/gesturerange')
local Blitbuffer = require('ffi/blitbuffer')
local Screen = require('device').screen
local json = require('json')
local BASE = '/mnt/us/kindle-desk/'
local Theme = dofile('/mnt/us/koreader/plugins/kindledesk.koplugin/theme.lua')
local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function read(path)
    local f = io.open(path, 'r')
    if not f then return nil end
    local text = f:read('*a'); f:close(); return text
end
local function write(path, text)
    local f = io.open(path, 'w')
    if not f then return false end
    f:write(text); f:close(); return true
end
local function request(action)
    local url = (read(BASE .. 'server-url.txt') or ''):gsub('%s+$', ''):gsub('/dashboard%.png$', '')
    local token = (read(BASE .. 'api-token.txt') or ''):gsub('%s+$', '')
    if token == '' then return nil, 'Pairing key missing. Reinstall Kindle Desk.' end
    if not url:match('^https?://') then return nil, 'Invalid server URL.' end
    local response = BASE .. 'api-response.json'
    os.remove(response)
    local command = 'curl -sS --connect-timeout 4 --max-time 16 --max-filesize 1000000 -H '
        .. quote('X-Kindle-Token: ' .. token) .. ' -o ' .. quote(response)
    if action then
        if not write(BASE .. 'api-request.json', json.encode(action)) then return nil, 'Unable to write request.' end
        command = command .. ' -H ' .. quote('Content-Type: application/json') .. ' --data-binary @' .. quote(BASE .. 'api-request.json')
    end
    command = command .. ' ' .. quote(url .. (action and '/api/action' or '/api/state')) .. ' 2>>' .. quote(BASE .. 'dashboard.log')
    local result = os.execute(command)
    if result ~= 0 and result ~= true then return nil, 'PC server unreachable. Check Wi-Fi and the server.' end
    local ok, data = pcall(json.decode, read(response) or '')
    if not ok or type(data) ~= 'table' then return nil, 'Server needs the interactive update and a restart.' end
    if data.error then return nil, data.error end
    if action then
        if data.ok ~= true then return nil, 'Change was not confirmed.' end
    elseif type(data.tasks) ~= 'table' then return nil, 'Invalid dashboard response.' end
    return data
end
local function message(text)
    UIManager:show(InfoMessage:new{ text = text, timeout = 5 })
end

local Dashboard = InputContainer:extend{ modal = true, covers_fullscreen = true }
function Dashboard:init()
    self.page = 1
    self.companion_index = tonumber(read(BASE .. 'companion.txt')) or 1
    self.companion_index = math.max(1, math.min(#Theme.companions, math.floor(self.companion_index)))
    self.previous_rotation = Screen:getRotationMode()
    if Screen:getWidth() < Screen:getHeight() then
        Screen:setRotationMode(Screen.DEVICE_ROTATED_CLOCKWISE or 1)
    end
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.ges_events = { Tap = { GestureRange:new{ ges = 'tap', range = self.dimen } } }
    self.key_events = { Close = { { 'Back' } } }
    self:rebuild()
    self.tick = function()
        if self.closed then return end
        if not self.editing then self:nextCompanion(false); self:refresh(false) end
        if not self.closed then UIManager:scheduleIn(300, self.tick) end
    end
    UIManager:scheduleIn(300, self.tick)
end
function Dashboard:nextCompanion(repaint)
    self.companion_index = self.companion_index % #Theme.companions + 1
    write(BASE .. 'companion.txt', tostring(self.companion_index))
    if repaint ~= false then self:rebuild() end
end
function Dashboard:onTap(_, gesture)
    local r = self.sprite_hit and self.sprite_hit.hit_rect
    local pos = gesture and gesture.pos
    if r and pos and pos.x >= r.x and pos.x < r.x+r.w and pos.y >= r.y and pos.y < r.y+r.h then
        self:nextCompanion(true)
    end
    return true
end
function Dashboard:rebuild()
    if self[1] then self[1]:free() end
    local scale = math.min(self.dimen.w / 800, self.dimen.h / 600)
    local function px(n) return math.floor(n * scale) end
    local function text(value, size, width)
        return TextWidget:new{ text = tostring(value or ''), face = Font:getFace('cfont', px(size)), max_width = px(width or 760) }
    end
    local function gap(n) return VerticalSpan:new{ width = px(n) } end
    local function line(w) return LineWidget:new{ dimen = Geom:new{ w = px(w), h = px(2) }, background = Blitbuffer.COLOR_BLACK } end
    local function panel(w, h, content)
        return FrameContainer:new{ width = px(w), height = px(h), padding = px(12), margin = 0,
            bordersize = px(2), radius = 0, background = Blitbuffer.COLOR_WHITE, content }
    end
    local tasks, remaining = self.state.tasks, 0
    for _, task in ipairs(tasks) do if not task.done then remaining = remaining + 1 end end
    self.page_size = 3
    local pages = math.max(1, math.ceil(#tasks / self.page_size))
    self.page = math.max(1, math.min(self.page, pages))

    local companion = Theme.companions[self.companion_index]
    local left = VerticalGroup:new{ align = 'left' }
    local function addLeft(w) left[#left + 1] = w end
    addLeft(HorizontalGroup:new{ text('OVERWORLD WEATHER', 13, 184), HorizontalSpan:new{width=px(8)}, Theme.Weather:new{condition=self.state.weather} }); addLeft(gap(1))
    addLeft(text(self.state.city, 21, 222)); addLeft(gap(5))
    addLeft(TextBoxWidget:new{ text = self.state.weather, face = Font:getFace('cfont', px(17)), width = px(222) })
    addLeft(gap(6)); addLeft(text((self.state.weather_status ~= '' and self.state.weather_status) or ('Observed ' .. (self.state.weather_time or ''):sub(-5)), 12, 222))
    addLeft(gap(6)); addLeft(line(222)); addLeft(gap(4))
    local sprite = '/mnt/us/koreader/plugins/kindledesk.koplugin/assets/' .. companion.file
    self.sprite_hit = CenterContainer:new{ dimen = Geom:new{ w = px(222), h = px(116) },
        ImageWidget:new{ file = sprite, alpha = true, width = px(112), height = px(112), scale_factor = 0, use_legacy_image_scaling = true } }
    self.sprite_hit.paintTo = function(widget, bb, x, y)
        widget.hit_rect = { x=x, y=y, w=widget.dimen.w, h=widget.dimen.h }
        CenterContainer.paintTo(widget, bb, x, y)
    end
    addLeft(self.sprite_hit)
    addLeft(text(companion.name .. '  /  No. ' .. string.format('%03d', companion.id), 18, 222)); addLeft(gap(3))
    addLeft(text(companion.kind .. ' · TAP TO SWITCH', 10, 222))

    local right = VerticalGroup:new{ align = 'left' }
    local function addRight(w) right[#right + 1] = w end
    addRight(text("TRAINER QUEST LOG", 21, 462)); addRight(gap(4))
    addRight(text((#tasks - remaining) .. ' / ' .. #tasks .. ' complete   ·   ' .. remaining .. ' remaining', 14, 462))
    addRight(gap(7)); addRight(Theme.Progress:new{ width=px(462), fraction=#tasks > 0 and (#tasks-remaining)/#tasks or 0 }); addRight(gap(4))
    local rows = {}
    for index = (self.page - 1) * self.page_size + 1, math.min(self.page * self.page_size, #tasks) do
        local task = tasks[index]
        rows[#rows + 1] = {
            { text = task.done and '[x]' or '[ ]', width = px(48), height = px(43), font_size = px(19), callback = function()
                self:mutate{ action = 'set_done', id = task.id, done = not task.done }
            end },
            { text = task.text, align = 'left', font_size = px(18), font_bold = false, callback = function() self:editTask(task) end },
            { text = '×', width = px(42), font_size = px(22), callback = function()
                self.editing = true
                UIManager:show(ConfirmBox:new{ text = 'Delete this quest?\n' .. task.text,
                    ok_callback = function() self.editing = false; self:mutate{ action = 'delete', id = task.id } end,
                    cancel_callback = function() self.editing = false end })
            end },
        }
    end
    local task_area = #rows > 0 and ButtonTable:new{ width = px(462), buttons = rows }
        or text('A fresh adventure. Add your first quest.', 17, 462)
    addRight(FrameContainer:new{ width = px(462), height = px(168), padding = 0, margin = 0, bordersize = 0, task_area })
    addRight(ButtonTable:new{ width = px(462), buttons = { {
        { text = '<', enabled = self.page > 1, callback = function() self.page = self.page - 1; self:rebuild() end },
        { text = self.page .. ' / ' .. pages, enabled = false, callback = function() end },
        { text = '>', enabled = self.page < pages, callback = function() self.page = self.page + 1; self:rebuild() end },
        { text = '+ Quest', font_size = px(17), callback = function() self:editTask() end },
    } } })
    addRight(gap(5)); addRight(text(self.state.note, 14, 462))

    local group = VerticalGroup:new{ align = 'left' }
    group[#group + 1] = HorizontalGroup:new{
        text('POKÉ DESK', 27, 290),
        HorizontalSpan:new{ width = px(40) },
        text(self.state.date, 16, 460),
    }
    group[#group + 1] = gap(8)
    group[#group + 1] = HorizontalGroup:new{ align = 'top', panel(250, 340, left), HorizontalSpan:new{ width = px(20) }, panel(490, 340, right) }
    group[#group + 1] = gap(6)
    group[#group + 1] = Theme.Scene:new{ width=px(760), height=px(82), biome=companion.biome, caption=companion.place .. '  /  ' .. companion.name }
    group[#group + 1] = gap(4)
    group[#group + 1] = ButtonTable:new{ width = px(760), buttons = { {
        { text = 'Trainer note', font_size = px(15), callback = function() self:input('Desk note', self.state.note or '', function(value) return self:mutate{ action = 'note', text = value } end) end },
        { text = 'Update / encounter', font_size = px(15), callback = function() self:nextCompanion(false); self:refresh(true) end },
        { text = 'Leave camp', font_size = px(15), callback = function() self:onClose() end },
    } } }
    group[#group + 1] = gap(4)
    group[#group + 1] = text((self.offline and 'OFFLINE · cached data' or 'LAST SYNC ' .. (self.state.updated or '')) .. '     /     Weather by Open-Meteo', 11, 760)
    self[1] = FrameContainer:new{ width = self.dimen.w, height = self.dimen.h,
        padding = px(20), margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE, group }
    UIManager:setDirty(self, 'full')
end
function Dashboard:input(title, initial, save)
    self.editing = true
    local dialog
    dialog = InputDialog:new{ title = title, input = initial, buttons = { {
        { text = 'Cancel', id = 'close', callback = function() self.editing = false; UIManager:close(dialog) end },
        { text = 'Save', is_enter_default = true, callback = function()
            local value = dialog:getInputText()
            if save(value) then self.editing = false; UIManager:close(dialog) end
        end },
    } } }
    UIManager:show(dialog); dialog:onShowKeyboard()
end
function Dashboard:editTask(task)
    self:input(task and 'Edit quest' or 'New quest', task and task.text or '', function(value)
        return self:mutate{ action = task and 'edit' or 'add', id = task and task.id or nil, text = value }
    end)
end
function Dashboard:mutate(action)
    local result, err = request(action)
    if not result then message('Not confirmed: ' .. err .. '\nRefresh before retrying.'); return false end
    self:refresh(true)
    return true
end
function Dashboard:refresh(show_error)
    local state, err = request()
    if state then
        self.state = state; self.offline = false
        write(BASE .. 'state-cache.json', json.encode(state))
    else
        self.offline = true
        if show_error then message(err .. '\nShowing the last synced data.') end
    end
    self:rebuild()
end
function Dashboard:onClose() UIManager:close(self); return true end
function Dashboard:onCloseWidget()
    self.closed = true; UIManager:unschedule(self.tick)
    if self[1] then self[1]:free(); self[1] = nil end
    if self.previous_rotation ~= nil then Screen:setRotationMode(self.previous_rotation) end
    UIManager:setDirty(nil, 'full')
end
local KindleDesk = WidgetContainer:extend{ name = 'kindledesk', is_doc_only = false }
function KindleDesk:init() self.ui.menu:registerToMainMenu(self) end
function KindleDesk:addToMainMenu(menu_items)
    menu_items.kindle_desk = { text = 'Kindle Desk', sorting_hint = 'tools', callback = function()
        local state, err = request()
        local offline = not state
        if not state then
            local ok, cached = pcall(json.decode, read(BASE .. 'state-cache.json') or '')
            if ok and type(cached) == 'table' and type(cached.tasks) == 'table' then state = cached end
        end
        if not state then message(err); return end
        if not offline then write(BASE .. 'state-cache.json', json.encode(state)) end
        UIManager:show(Dashboard:new{ state = state, offline = offline })
        if offline then message(err .. '\nShowing cached data.') end
    end }
end
return KindleDesk
