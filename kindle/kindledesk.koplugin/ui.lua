local TextWidget=require('ui/widget/textwidget')
local TextBoxWidget=require('ui/widget/textboxwidget')
local ImageWidget=require('ui/widget/imagewidget')
local Font=require('ui/font')
local BB=require('ffi/blitbuffer')
local Geom=require('ui/geometry')
local Theme=dofile('/mnt/us/koreader/plugins/kindledesk.koplugin/theme.lua')
local ASSETS='/mnt/us/koreader/plugins/kindledesk.koplugin/assets/'
local title_font='../plugins/kindledesk.koplugin/assets/fonts/PressStart2P-Regular.ttf'
local body_font='../plugins/kindledesk.koplugin/assets/fonts/VT323-Regular.ttf'
local Draw={}
function Draw.paint(view,bb,origin_x,origin_y)
    for _,widget in ipairs(view.widgets) do if widget.free then widget:free() end end
    view.widgets={}; view.hits={}
    local sx,sy=view.dimen.w/800,view.dimen.h/600
    local function X(n) return origin_x+math.floor(n*sx) end
    local function Y(n) return origin_y+math.floor(n*sy) end
    local black,white,gray=BB.COLOR_BLACK,BB.COLOR_WHITE,BB.Color8(180)
    local function rect(x,y,w,h,color) bb:paintRect(X(x),Y(y),math.floor(w*sx),math.floor(h*sy),color or black) end
    local function frame(x,y,w,h,active)
        rect(x,y,w,h); rect(x+2,y+2,w-4,h-4,active and black or white)
    end
    local function label(value,x,y,size,width,style,color)
        local face=Font:getFace(style=='title' and title_font or body_font,size) or Font:getFace('cfont',size)
        local widget=TextWidget:new{text=tostring(value or ''),face=face,max_width=math.floor((width or 740)*sx),fgcolor=color or black}
        view.widgets[#view.widgets+1]=widget; widget:paintTo(bb,X(x),Y(y))
        return widget:getSize()
    end
    local function paragraph(value,x,y,size,width,height)
        local widget=TextBoxWidget:new{text=tostring(value or ''),face=Font:getFace(body_font,size),width=math.floor(width*sx),height=math.floor(height*sy),height_adjust=true}
        view.widgets[#view.widgets+1]=widget; widget:paintTo(bb,X(x),Y(y))
    end
    local function hit(id,x,y,w,h,callback)
        view.hits[#view.hits+1]={id=id,x=X(x),y=Y(y),w=math.floor(w*sx),h=math.floor(h*sy),callback=callback}
    end
    local function button(id,text,x,y,w,h,callback,active,disabled)
        frame(x,y,w,h,active)
        label(text,x+12,y+math.floor((h-15)/2),12,w-24,'title',disabled and gray or (active and white or black))
        if not disabled then hit(id,x,y,w,h,callback) end
    end
    local function ball(x,y,size,filled)
        local cell=size/16
        for row=0,15 do for col=0,15 do
            local dx,dy=col-7.5,row-7.5
            local d=dx*dx+dy*dy
            if d<=56 then
                local color=white
                if d>=37 or row==7 or row==8 or (filled and row<7) then color=black end
                if d<=8 then color=black end
                if d<=2 then color=white end
                rect(x+col*cell,y+row*cell,math.ceil(cell),math.ceil(cell),color)
            end
        end end
    end
    local function sprite(p,x,y,size)
        local widget=ImageWidget:new{file=ASSETS..p.file,alpha=true,width=math.floor(size*sx),height=math.floor(size*sy),scale_factor=0,use_legacy_image_scaling=true}
        view.widgets[#view.widgets+1]=widget; widget:paintTo(bb,X(x),Y(y))
    end
    local companion=Theme.companions[view.game.data.index]
    local shifted=os.time()+(view.state.utc_offset_seconds or 19800)
    rect(0,0,800,600,white)
    ball(22,19,24,true)
    label('POKETCH',60,20,20,220,'title')
    label(os.date('!%a %d %b',shifted):upper(),310,18,24,180)
    if view.offline then label('OFFLINE',500,22,17,90) end
    button('sleep','SLEEP',600,12,124,38,function() view:sleep() end)
    button('exit','X',740,12,44,38,function() view:onClose() end)
    local tabs={{'encounter','ENCOUNTER'},{'weather','WEATHER'},{'quests','QUESTS'},{'party','PARTY'}}
    for i,tab in ipairs(tabs) do
        local id=tab[1]
        button('tab-'..id,tab[2],20+(i-1)*194,62,182,44,function() view:switch(id) end,view.tab==id)
    end
    if view.tab=='encounter' then
        label('DIGITAL WATCH',36,142,12,300,'title')
        label(os.date('!%H:%M',shifted),32,169,104,360)
        label(os.date('!%A',shifted):upper(),38,286,30,330)
        label(companion.place,38,325,21,335)
        local count=#view.game.data.caught
        ball(38,374,28,true); label(count..' / '..#Theme.companions..' caught',80,374,27,260)
        button('open-party','VIEW PARTY',36,430,270,46,function() view:switch('party') end)
        label('WILD ENCOUNTER',426,133,13,340,'title')
        sprite(companion,476,165,164)
        hit('companion',432,159,290,174,function() view:nextCompanion(true) end)
        label(companion.name,426,333,#companion.name>17 and 14 or 18,330,'title')
        label('#'..string.format('%03d',companion.id)..' / '..companion.kind,428,365,23,330)
        local caught=view.game:has(companion.id)
        button('catch',caught and 'CAUGHT!' or 'CATCH',426,406,168,50,function() view:catch() end,caught,caught)
        button('next','NEXT',608,406,148,50,function() view:nextCompanion(true) end)
        label('Tap the Pokemon for a new encounter.',426,470,18,340)
    elseif view.tab=='weather' then
        label('ROUTE WEATHER',36,133,18,600,'title')
        label(view.state.city,36,176,42,600)
        local weather=view.state.weather or 'Weather unavailable'
        local first,rest=weather:match('([^\n]+)\n?(.*)')
        frame(32,236,736,162)
        label(first or weather,54,255,44,690)
        label(rest,54,315,27,690)
        label(view.state.weather_status or '',54,358,20,690)
        label('Observed: '..(view.state.weather_time or '--'),36,413,21,570)
        label('Open-Meteo / synced '..(view.state.updated or '--'),36,444,20,560)
        button('refresh-weather','UPDATE',596,428,172,48,function() view:refresh(true) end)
    elseif view.tab=='quests' then
        local tasks=view.state.tasks or {}
        local done=0; for _,t in ipairs(tasks) do if t.done then done=done+1 end end
        label('QUEST LOG',32,126,17,400,'title')
        label(done..' / '..#tasks..' complete',540,123,25,230)
        rect(32,154,736,6,gray)
        if #tasks>0 and done>0 then rect(32,154,math.floor(736*done/#tasks),6) end
        local pages=math.max(1,math.ceil(#tasks/5)); view.page=math.min(math.max(1,view.page),pages)
        if #tasks==0 then label('Your next adventure starts with one quest.',36,224,28,700) end
        for i=(view.page-1)*5+1,math.min(view.page*5,#tasks) do
            local task=tasks[i]; local y=172+((i-1)%5)*54
            ball(42,y+8,32,task.done)
            hit('task-'..task.id,28,y,60,50,function() view:mutate{action='set_done',id=task.id,done=not task.done} end)
            label(task.text,100,y+9,28,594)
            hit('edit-'..task.id,94,y,606,50,function() view:editTask(task) end)
            label('x',730,y+5,30,30)
            hit('delete-'..task.id,708,y,60,50,function() view:deleteTask(task) end)
            rect(32,y+51,736,1,gray)
        end
        button('prev-quests','<',32,454,48,38,function() view.page=view.page-1; view:rebuild() end,false,view.page==1)
        label(view.page..'/'..pages,94,458,25,70)
        button('next-quests','>',160,454,48,38,function() view.page=view.page+1; view:rebuild() end,false,view.page==pages)
        button('new-quest','+ QUEST',232,454,180,38,function() view:editTask() end)
        button('note','NOTE',436,454,142,38,function() view:editNote() end)
        button('refresh-quests','UPDATE',602,454,166,38,function() view:refresh(true) end)
    elseif view.tab=='party' then
        local caught=view.game.data.caught
        local pages=math.max(1,math.ceil(#caught/6)); view.party_page=math.min(math.max(1,view.party_page),pages)
        label('YOUR PARTY',32,126,17,500,'title')
        label(#caught..' / '..#Theme.companions..' caught',540,123,25,230)
        if #caught==0 then
            ball(372,225,56,false)
            label('Your party is waiting.',244,308,30,440)
            label('Catch a Pokemon on the Encounter screen.',156,350,25,620)
        end
        for i=(view.party_page-1)*6+1,math.min(view.party_page*6,#caught) do
            local slot=(i-1)%6
            local x=32+(slot%3)*250; local y=166+math.floor(slot/3)*137
            local pokemon,index
            for j,p in ipairs(Theme.companions) do if p.id==caught[i] then pokemon=p; index=j; break end end
            if pokemon then
                frame(x,y,236,125)
                sprite(pokemon,x+6,y+8,80)
                label(pokemon.name,x+94,y+17,#pokemon.name>12 and 8 or 11,136,'title')
                label('#'..string.format('%03d',pokemon.id),x+94,y+43,24,130)
                ball(x+99,y+77,24,true)
                hit('party-'..pokemon.id,x,y,236,125,function() view:selectCompanion(index) end)
            end
        end
        label('Tap a partner to visit.',32,464,23,480)
        button('prev-party','<',596,454,48,38,function() view.party_page=view.party_page-1; view:rebuild() end,false,view.party_page==1)
        label(view.party_page..'/'..pages,650,462,18,66)
        button('next-party','>',720,454,48,38,function() view.party_page=view.party_page+1; view:rebuild() end,false,view.party_page==pages)
    end
    -- Scenery occupies the entire bottom edge. No captions, footers, or controls overlay it.
    local scene=Theme.Scene:new{width=view.dimen.w,height=math.floor(90*sy),biome=companion.biome}
    view.widgets[#view.widgets+1]=scene
    scene:paintTo(bb,origin_x,Y(510))
end
return Draw
