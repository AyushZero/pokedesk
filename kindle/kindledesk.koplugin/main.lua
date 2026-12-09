local WidgetContainer = require('ui/widget/container/widgetcontainer')
local InputContainer = require('ui/widget/container/inputcontainer')
local FrameContainer = require('ui/widget/container/framecontainer')
local VerticalGroup = require('ui/widget/verticalgroup')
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
    self.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    self.ges_events = { Tap = { GestureRange:new{ ges = 'tap', range = self.dimen } } }
    self.key_events = { Close = { { 'Back' } } }
    self:rebuild()
    self.tick = function()
        if self.closed then return end
        if not self.editing then self:refresh(false) end
        if not self.closed then UIManager:scheduleIn(300, self.tick) end
    end
    UIManager:scheduleIn(300, self.tick)
end
function Dashboard:onTap() return true end
function Dashboard:rebuild()
    if self[1] then self[1]:free() end
    local width = self.dimen.w - 32
    local scale = math.min(self.dimen.w / 600, self.dimen.h / 800)
    local function text(value, size)
        return TextWidget:new{ text = tostring(value or ''), face = Font:getFace('cfont', math.floor(size * scale)), max_width = width }
    end
    local group = VerticalGroup:new{ align = 'left' }
    local function add(widget) group[#group + 1] = widget end
    local function gap(h) add(VerticalSpan:new{ width = math.floor(h * scale) }) end
    add(text('KINDLE DESK', 17)); gap(10)
    add(text(self.state.date, 25)); gap(14)
    add(text(self.state.city, 21)); gap(8)
    add(TextBoxWidget:new{ text = self.state.weather, face = Font:getFace('cfont', math.floor(23 * scale)), width = width })
    gap(5); add(text('Weather ' .. (self.state.weather_time or '') .. ' ' .. (self.state.weather_status or ''), 13)); gap(15)
    local tasks, remaining = self.state.tasks, 0
    for _, task in ipairs(tasks) do if not task.done then remaining = remaining + 1 end end
    self.page_size = self.dimen.h >= self.dimen.w and 5 or 2
    local pages = math.max(1, math.ceil(#tasks / self.page_size))
    self.page = math.max(1, math.min(self.page, pages))
    add(text('TODAY / ' .. remaining .. ' TO DO', 18)); gap(8)
    local rows = {}
    for index = (self.page - 1) * self.page_size + 1, math.min(self.page * self.page_size, #tasks) do
        local task = tasks[index]
        rows[#rows + 1] = {
            { text = task.done and '[x]' or '[ ]', width = math.floor(62 * scale), height = math.floor(43 * scale), callback = function()
                self:mutate{ action = 'set_done', id = task.id, done = not task.done }
            end },
            { text = task.text, align = 'left', font_size = math.floor(19 * scale), callback = function() self:editTask(task) end },
            { text = 'Del', width = math.floor(62 * scale), font_size = math.floor(17 * scale), callback = function()
                self.editing = true
                UIManager:show(ConfirmBox:new{ text = 'Delete this task?\n' .. task.text,
                    ok_callback = function() self.editing = false; self:mutate{ action = 'delete', id = task.id } end,
                    cancel_callback = function() self.editing = false end })
            end },
        }
    end
    if #rows > 0 then add(ButtonTable:new{ width = width, buttons = rows }) else add(text('No tasks yet. Add your first one.', 20)) end
    gap(6)
    add(ButtonTable:new{ width = width, buttons = {
        {
            { text = '<', enabled = self.page > 1, callback = function() self.page = self.page - 1; self:rebuild() end },
            { text = self.page .. ' / ' .. pages, enabled = false, callback = function() end },
            { text = '>', enabled = self.page < pages, callback = function() self.page = self.page + 1; self:rebuild() end },
            { text = '+ Add', callback = function() self:editTask() end },
        },
        {
            { text = 'Note', callback = function() self:input('Desk note', self.state.note or '', function(value) return self:mutate{ action = 'note', text = value } end) end },
            { text = 'Refresh', callback = function() self:refresh(true) end },
            { text = 'Exit', callback = function() self:onClose() end },
        },
    } })
    gap(10); add(text(self.state.note, 18)); gap(8)
    add(text((self.offline and 'OFFLINE - cached' or 'Synced ' .. (self.state.updated or '')) .. ' | Open-Meteo', 13))
    self[1] = FrameContainer:new{ width = self.dimen.w, height = self.dimen.h,
        padding = 16, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE, group }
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
    self:input(task and 'Edit task' or 'New task', task and task.text or '', function(value)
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
