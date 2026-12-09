require('setupkoenv')
G_defaults = require('luadefaults'):open()
G_reader_settings = require('luasettings'):open('settings.reader.lua')
local Device = require('device')
require('document/canvascontext'):init(Device)
local Screen = Device.screen
local original_rotation = Screen:getRotationMode()
local UIManager = require('ui/uimanager')
local Plugin = dofile('plugins/kindledesk.koplugin/main.lua')
local plugin = Plugin:new{ ui = { menu = { registerToMainMenu = function() end } } }
local menu = {}; plugin:addToMainMenu(menu); menu.kindle_desk.callback()
local view = UIManager._window_stack[#UIManager._window_stack].widget
assert(view.state, 'Dashboard did not load')
local original_index = view.companion_index
local BB = require('ffi/blitbuffer'); local bb = BB.new(800,600,BB.TYPE_BB8)
local Theme = dofile('plugins/kindledesk.koplugin/theme.lua')
for i=1,#Theme.companions do
    view.companion_index=i; view:rebuild(); bb:fill(BB.COLOR_WHITE); view:paintTo(bb,0,0)
    assert(view[1][1]:getSize().h <= 560, 'Screen overflow at companion ' .. i)
    if i<=4 then bb:writePNG('/mnt/us/kindle-desk/biome-' .. i .. '.png') end
end
local before = view.companion_index
local r=view.sprite_hit.hit_rect
view:onTap(nil,{pos={x=r.x+r.w/2,y=r.y+r.h/2}})
assert(view.companion_index~=before, 'Sprite tap did not change companion')
assert(not view.closed,'Sprite tap closed dashboard')
view:paintTo(bb,0,0)
local after=view.companion_index
view:onTap(nil,{pos={x=1,y=1}})
assert(view.companion_index==after and not view.closed,'Blank tap changed state')
-- Simulate the scheduled callback without changing tasks or contacting the host.
local saved_refresh=view.refresh
view.refresh=function(self) self:rebuild() end
view.tick()
assert(view.companion_index~=after,'Timed refresh did not change companion')
view.refresh=saved_refresh
view.companion_index=original_index
local f=io.open('/mnt/us/kindle-desk/companion.txt','w'); f:write(tostring(original_index)); f:close()
view:onClose(); assert(Screen:getRotationMode()==original_rotation)
bb:free()
print('All 12 companions rendered; 4 biome previews; tap and timer cycling verified; blank taps safe; rotation restored.')

