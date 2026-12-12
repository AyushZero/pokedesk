local WidgetContainer = require('ui/widget/container/widgetcontainer')
local InputContainer = require('ui/widget/container/inputcontainer')
local InputDialog = require('ui/widget/inputdialog')
local ConfirmBox = require('ui/widget/confirmbox')
local InfoMessage = require('ui/widget/infomessage')
local UIManager = require('ui/uimanager')
local Geom = require('ui/geometry')
local GestureRange = require('ui/gesturerange')
local Screen = require('device').screen
local Device = require('device')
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

local Game = dofile('/mnt/us/koreader/plugins/kindledesk.koplugin/game.lua')
local Draw = dofile('/mnt/us/koreader/plugins/kindledesk.koplugin/ui.lua')
local Dashboard = InputContainer:extend{ modal=true, covers_fullscreen=true }
function Dashboard:init()
    self.tab='encounter'; self.page=1; self.party_page=1
    self.game=Game.open(self.game_path or BASE..'collection.json',Theme.companions,tonumber(read(BASE..'companion.txt')) or 1)
    self.previous_rotation=Screen:getRotationMode()
    if Screen:getWidth()<Screen:getHeight() then Screen:setRotationMode(Screen.DEVICE_ROTATED_CLOCKWISE or 1) end
    self.dimen=Geom:new{x=0,y=0,w=Screen:getWidth(),h=Screen:getHeight()}
    self.ges_events={ Tap={GestureRange:new{ges='tap',range=self.dimen}} }
    self.key_events={Close={{'Back'}}}
    self.widgets={}; self.hits={}
    self.tick=function()
        if self.closed then return end
        if not self.editing then self:nextCompanion(false); self:refresh(false) end
        if not self.closed then UIManager:scheduleIn(300,self.tick) end
    end
    self.clock_tick=function()
        if self.closed then return end
        if self.tab=='encounter' and not self.editing then self:rebuild() end
        UIManager:scheduleIn(60,self.clock_tick)
    end
    UIManager:scheduleIn(300,self.tick); UIManager:scheduleIn(60,self.clock_tick)
    if self.game.error then message(self.game.error) end
end
function Dashboard:rebuild() UIManager:setDirty(self,'full') end
function Dashboard:paintTo(bb,x,y) Draw.paint(self,bb,x,y) end
function Dashboard:onTap(_,gesture)
    local p=gesture and gesture.pos
    if p then
        for i=#self.hits,1,-1 do
            local r=self.hits[i]
            if p.x>=r.x and p.x<r.x+r.w and p.y>=r.y and p.y<r.y+r.h then r.callback(); break end
        end
    end
    return true
end
function Dashboard:switch(tab) self.tab=tab; self:rebuild() end
function Dashboard:sleep()
    local image=BASE..'screensaver/bg.png'
    local f=io.open(image,'rb')
    if not f then message('Sleep image missing. Copy bg.png into kindle-desk/screensaver on the Kindle.'); return false end
    f:close()
    if not Device:supportsScreensaver() or not UIManager.event_handlers.Suspend then
        message('Custom sleep images are not supported by this KOReader/device configuration.'); return false
    end
    local prepared,err=dofile('/mnt/us/koreader/plugins/kindledesk.koplugin/sleepimage.lua').prepare(
        image,BASE..'sleep-screen',Screen:getWidth(),Screen:getHeight())
    if not prepared then message('Unable to prepare sleep image: '..tostring(err)); return false end
    -- Use KOReader's normal screensaver and power-management path. The e-ink
    -- panel retains the image while suspended; no laptop or repaint loop is needed.
    local settings={
        screensaver_type='random_image', screensaver_dir=BASE..'sleep-screen',
        screensaver_show_message=false, screensaver_delay='disable',
        screensaver_stretch_images=false, screensaver_images_crop_to_fit=true,
        screensaver_rotate_auto_for_best_fit=true, screensaver_img_background='white',
    }
    for key,value in pairs(settings) do G_reader_settings:saveSetting(key,value) end
    UIManager:suspend()
    return true
end
function Dashboard:nextCompanion(repaint)
    local ok,err=self.game:next()
    if not ok then message(err) end
    if repaint~=false then self:rebuild() end
end
function Dashboard:catch()
    local ok,err=self.game:catch()
    if not ok then message(err) end
    self:rebuild()
    return ok
end
function Dashboard:selectCompanion(index)
    local ok,err=self.game:select(index)
    if ok then self.tab='encounter'; self:rebuild() else message(err) end
end
function Dashboard:input(title,initial,save)
    self.editing=true
    local dialog
    dialog=InputDialog:new{title=title,input=initial,buttons={{
        {text='Cancel',id='close',callback=function() self.editing=false; UIManager:close(dialog) end},
        {text='Save',is_enter_default=true,callback=function()
            if save(dialog:getInputText()) then self.editing=false; UIManager:close(dialog) end
        end},
    }}}
    UIManager:show(dialog); dialog:onShowKeyboard()
end
function Dashboard:editTask(task)
    self:input(task and 'Edit quest' or 'New quest',task and task.text or '',function(value)
        return self:mutate{action=task and 'edit' or 'add',id=task and task.id or nil,text=value}
    end)
end
function Dashboard:deleteTask(task)
    self.editing=true
    UIManager:show(ConfirmBox:new{text='Delete this quest?\n'..task.text,
        ok_callback=function() self.editing=false; self:mutate{action='delete',id=task.id} end,
        cancel_callback=function() self.editing=false end})
end
function Dashboard:editNote()
    self:input('Trainer note',self.state.note or '',function(value) return self:mutate{action='note',text=value} end)
end
function Dashboard:mutate(action)
    local result,err=request(action)
    if not result then message('Not confirmed: '..err..'\nRefresh before retrying.'); return false end
    self:refresh(true); return true
end
function Dashboard:refresh(show_error)
    local state,err=request()
    if state then self.state=state; self.offline=false; write(BASE..'state-cache.json',json.encode(state))
    else self.offline=true; if show_error then message(err..'\nShowing last synced data.') end end
    self:rebuild()
end
function Dashboard:onClose() UIManager:close(self); return true end
function Dashboard:onCloseWidget()
    self.closed=true; UIManager:unschedule(self.tick); UIManager:unschedule(self.clock_tick)
    for _,widget in ipairs(self.widgets) do if widget.free then widget:free() end end
    self.widgets={}
    if self.previous_rotation~=nil then Screen:setRotationMode(self.previous_rotation) end
    UIManager:setDirty(nil,'full')
end
local KindleDesk=WidgetContainer:extend{name='kindledesk',is_doc_only=false}
function KindleDesk:init() self.ui.menu:registerToMainMenu(self) end
function KindleDesk:addToMainMenu(menu_items)
    menu_items.kindle_desk={text='Pokétch',sorting_hint='tools',callback=function()
        local state,err=request()
        local offline=not state
        if not state then
            local ok,cached=pcall(json.decode,read(BASE..'state-cache.json') or '')
            if ok and type(cached)=='table' and type(cached.tasks)=='table' then state=cached end
        end
        if not state then state={tasks={},city='Weather unavailable',weather='Connect the laptop server to update.',weather_time='',weather_status='',note='',updated='',utc_offset_seconds=19800} end
        if not offline then write(BASE..'state-cache.json',json.encode(state)) end
        UIManager:show(Dashboard:new{state=state,offline=offline})
    end}
end
KindleDesk.Dashboard=Dashboard
return KindleDesk
