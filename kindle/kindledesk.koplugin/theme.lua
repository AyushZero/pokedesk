local Widget = require('ui/widget/widget')
local Geom = require('ui/geometry')
local BB = require('ffi/blitbuffer')
local TextWidget = require('ui/widget/textwidget')
local Font = require('ui/font')
local Theme = {}
Theme.companions = {
    { id=25, name='PIKACHU', kind='ELECTRIC', biome='grass', place='VIRIDIAN MEADOW', file='pikachu.png' },
    { id=7, name='SQUIRTLE', kind='WATER', biome='beach', place='CERULEAN COAST', file='7.png' },
    { id=1, name='BULBASAUR', kind='GRASS / POISON', biome='forest', place='VIRIDIAN FOREST', file='1.png' },
    { id=4, name='CHARMANDER', kind='FIRE', biome='cave', place='EMBER CAVERN', file='4.png' },
    { id=39, name='JIGGLYPUFF', kind='NORMAL / FAIRY', biome='grass', place='MOONLIT MEADOW', file='39.png' },
    { id=54, name='PSYDUCK', kind='WATER', biome='beach', place='SLOWPOKE SHORE', file='54.png' },
    { id=133, name='EEVEE', kind='NORMAL', biome='forest', place='VERDANT TRAIL', file='133.png' },
    { id=150, name='MEWTWO', kind='PSYCHIC', biome='cave', place='CERULEAN CAVE', file='150.png' },
    { id=143, name='SNORLAX', kind='NORMAL', biome='grass', place='ROUTE 12', file='143.png' },
    { id=147, name='DRATINI', kind='DRAGON', biome='beach', place='SAFARI LAGOON', file='147.png' },
    { id=52, name='MEOWTH', kind='NORMAL', biome='forest', place='ROUTE 5', file='52.png' },
    { id=151, name='MEW', kind='PSYCHIC', biome='cave', place='ANCIENT GROTTO', file='151.png' },
}
-- Original code-drawn pixel scenery: crisp at e-ink resolution, no image download at runtime.
local Scene = Widget:extend{}
function Scene:init() self.dimen = Geom:new{ w=self.width, h=self.height } end
function Scene:paintTo(bb,x,y)
    self.dimen.x,self.dimen.y=x,y
    local sx,sy=self.width/760,self.height/82
    local black,white,gray=BB.COLOR_BLACK,BB.COLOR_WHITE,BB.Color8(190)
    local function rect(a,b,w,h,c)
        local left,top=math.floor(a*sx),math.floor(b*sy)
        local right,bottom=math.min(self.width,math.floor((a+w)*sx)),math.min(self.height,math.floor((b+h)*sy))
        if right>left and bottom>top then bb:paintRect(x+left,y+top,right-left,bottom-top,c or black) end
    end
    local function grass(a,b)
        rect(a,b+6,16,2); rect(a+2,b+2,2,6); rect(a+6,b+4,2,4); rect(a+10,b,2,8); rect(a+14,b+4,2,4)
    end
    local function tree(a,b)
        rect(a+14,b+34,8,15); rect(a+10,b,16,5); rect(a+5,b+5,26,7); rect(a,b+12,36,20)
        rect(a+5,b+32,26,5); rect(a+10,b+10,16,2,white); rect(a+5,b+22,26,2,white)
    end
    rect(0,0,760,82,white)
    if self.biome=='beach' then
        rect(0,0,760,35,gray)
        for row=0,2 do for a=0,760,40 do
            local offset=(row%2)*18
            rect(a+offset,row*11+5,20,2,white); rect(a+offset+20,row*11+3,12,2,white)
        end end
        for a=0,760,48 do rect(a,34,24,3); rect(a+24,37,24,3) end
        for a=8,760,31 do rect(a,58+(a%17),2,2); rect(a+11,45+(a%13),2,2) end
        local function palm(a)
            rect(a+17,31,5,42); rect(a+13,35,5,14)
            rect(a+2,27,36,5); rect(a+7,22,25,5); rect(a+13,18,13,4)
            rect(a,32,8,4); rect(a+32,32,9,4); rect(a-3,36,7,5); rect(a+37,36,7,5)
        end
        palm(30); palm(690)
    elseif self.biome=='cave' then
        rect(0,0,760,82,gray)
        for a=0,760,48 do
            local h=12+(a%27)
            rect(a,0,36,8); rect(a+6,8,24,8); rect(a+12,16,12,h); rect(a+16,16+h,4,6)
            rect(a+8,65,26,3); rect(a+12,61,18,4); rect(a+18,58,6,3)
        end
    else
        for a=0,760,26 do grass(a,60+(a%11)) end
        for a=0,760,48 do grass(a+12,40+(a%9)) end
        if self.biome=='forest' then
            for a=0,760,46 do tree(a,-7) end
        else
            for a=0,760,76 do rect(a,19,28,3,gray); rect(a+6,13,16,6,gray) end
            tree(30,2); tree(690,0)
        end
    end
    -- A battle dialogue box, kept clear of the scenic edges.
    rect(190,20,380,48,black); rect(193,23,374,42,white)
    local label=TextWidget:new{ text=self.caption, face=Font:getFace('cfont',math.floor(16*sx)), max_width=math.floor(350*sx) }
    label:paintTo(bb,x+math.floor(205*sx),y+math.floor(29*sy)); label:free()
    local hint=TextWidget:new{ text='Tap your partner to meet another Pokémon.', face=Font:getFace('cfont',math.floor(12*sx)), max_width=math.floor(350*sx) }
    hint:paintTo(bb,x+math.floor(205*sx),y+math.floor(49*sy)); hint:free()
end
Theme.Scene=Scene
local Progress = Widget:extend{}
function Progress:init() self.dimen=Geom:new{w=self.width,h=10} end
function Progress:paintTo(bb,x,y)
    self.dimen.x,self.dimen.y=x,y
    bb:paintRect(x,y,self.width,10,BB.COLOR_BLACK)
    bb:paintRect(x+2,y+2,self.width-4,6,BB.COLOR_WHITE)
    local filled=math.floor((self.width-4)*self.fraction)
    if filled>0 then bb:paintRect(x+2,y+2,filled,6,BB.COLOR_BLACK) end
end
Theme.Progress=Progress
local Weather = Widget:extend{}
function Weather:init() self.dimen=Geom:new{w=24,h=24} end
function Weather:paintTo(bb,x,y)
    local function r(a,b,w,h,c) bb:paintRect(x+a,y+b,w,h,c or BB.COLOR_BLACK) end
    local value=(self.condition or ''):lower()
    if value:find('clear') then
        r(7,7,10,10); r(9,9,6,6,BB.COLOR_WHITE)
        r(11,1,2,4); r(11,19,2,4); r(1,11,4,2); r(19,11,4,2)
        r(3,3,3,3); r(18,3,3,3); r(3,18,3,3); r(18,18,3,3)
    else
        r(5,6,13,4); r(2,10,20,7); r(5,17,13,2)
        r(6,10,12,4,BB.COLOR_WHITE)
        if value:find('rain') or value:find('drizzle') or value:find('storm') then
            r(5,20,2,4); r(11,19,2,4); r(17,20,2,4)
        end
    end
end
Theme.Weather=Weather
return Theme
