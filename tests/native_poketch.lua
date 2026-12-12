-- Run from /mnt/us/koreader with ./luajit PATH/native_poketch.lua.
-- Uses a separate temporary collection and sample data, never personal tasks or catches.
require('setupkoenv')
G_defaults=require('luadefaults'):open()
G_reader_settings=require('luasettings'):open('settings.reader.lua')
local Device=require('device')
require('document/canvascontext'):init(Device)
local Screen=Device.screen
local original_rotation=Screen:getRotationMode()
local UIManager=require('ui/uimanager')
local BB=require('ffi/blitbuffer')
assert(require('ui/font'):getFace('../plugins/kindledesk.koplugin/assets/fonts/PressStart2P-Regular.ttf',16),'Retro heading font missing')
assert(require('ui/font'):getFace('../plugins/kindledesk.koplugin/assets/fonts/VT323-Regular.ttf',26),'Retro body font missing')
local Plugin=dofile('plugins/kindledesk.koplugin/main.lua')
local Theme=dofile('plugins/kindledesk.koplugin/theme.lua')
local Game=dofile('plugins/kindledesk.koplugin/game.lua')
local base='/mnt/us/kindle-desk/'
local test_path=base..'collection-test.json'
os.remove(test_path)
local view
local ok,err=xpcall(function()
    local sample={city='New Delhi',weather='24°C · Clear sky\nFeels 23° · Humidity 41%',weather_time='Sample weather',weather_status='',updated='12:00',utc_offset_seconds=19800,note='One small adventure at a time.',tasks={}}
    for i,name in ipairs({'Plan the day','Finish one small thing','Take a walk','Read a chapter','Drink some water','A quest on the next page'}) do
        sample.tasks[i]={id=tostring(i),text=name,done=i%2==0}
    end
    view=Plugin.Dashboard:new{state=sample,offline=false,game_path=test_path}
    UIManager:show(view)
    assert(Screen:getWidth()==800 and Screen:getHeight()==600)
    assert(view.game:select(1))
    local bb=BB.new(800,600,BB.TYPE_BB8)
    local function paint(name)
        view:paintTo(bb,0,0)
        for _,h in ipairs(view.hits) do
            assert(h.x>=0 and h.y>=0 and h.x+h.w<=800 and h.y+h.h<=510,'Hit target overlaps terrain: '..h.id)
        end
        if name then bb:writePNG(base..'poketch-'..name..'.png') end
    end
    local function tap(id)
        for _,h in ipairs(view.hits) do
            if h.id==id then view:onTap(nil,{pos={x=h.x+h.w/2,y=h.y+h.h/2}}); return end
        end
        error('Missing control '..id)
    end
    paint('encounter')
    tap('catch'); assert(#view.game.data.caught==1 and view.game:has(25))
    assert(Game.open(test_path,Theme.companions).data.caught[1]==25,'Catch not persisted')
    view:catch(); assert(#view.game.data.caught==1,'Duplicate catch')
    paint(); local old=view.game.data.index
    tap('companion'); assert(view.game.data.index~=old,'Companion tap failed')
    view:paintTo(bb,0,0)
    local stable=view.game.data.index
    view:onTap(nil,{pos={x=2,y=598}}); assert(view.game.data.index==stable and not view.closed)
    local old_refresh=view.refresh
    view.refresh=function(self) self:rebuild() end
    view.tick(); assert(view.game.data.index~=stable,'Timed encounter failed')
    view.refresh=old_refresh
    assert(view.game:select(2)); view:switch('weather'); paint('weather')
    view:switch('quests'); paint('quests')
    local action
    local old_mutate=view.mutate
    view.mutate=function(self,a) action=a; return true end
    tap('task-1'); assert(action.id=='1' and action.action=='set_done' and action.done==true,'Pokeball checkbox failed')
    view.mutate=old_mutate
    tap('next-quests'); assert(view.page==2); paint()
    tap('prev-quests'); assert(view.page==1)
    view:switch('party'); paint()
    for i=2,7 do assert(view.game:select(i)); assert(view.game:catch()) end
    view.party_page=1; view:switch('party'); paint('party')
    tap('next-party'); assert(view.party_page==2); paint()
    tap('party-133'); assert(view.tab=='encounter' and view.game.data.index==7,'Party selection failed')
    for i=1,#Theme.companions do
        assert(view.game:select(i)); view:switch('encounter'); paint()
    end
    view:onClose(); assert(Screen:getRotationMode()==original_rotation)
    bb:free()
    -- A corrupt collection must never be silently overwritten.
    local f=assert(io.open(test_path,'w')); f:write('not-json'); f:close()
    local broken=Game.open(test_path,Theme.companions)
    assert(broken.error and not broken:catch())
    f=assert(io.open(test_path)); assert(f:read('*a')=='not-json'); f:close()
end,debug.traceback)
if view and not view.closed then view:onClose() end
os.remove(test_path); os.remove(test_path..'.tmp')
assert(ok,err)
print('PASS: 4 screens; 12 companions; catch persistence/deduplication; party selection; Pokeball toggles; pagination; tap/timer cycling; terrain bounds; rotation restore; corrupt-file preservation.')
