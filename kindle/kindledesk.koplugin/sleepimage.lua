-- Prepare a center-cropped image for older KOReader releases without crop-to-fit.
local RenderImage=require('ui/renderimage')
local BB=require('ffi/blitbuffer')
local lfs=require('libs/libkoreader-lfs')
local SleepImage={}
function SleepImage.prepare(source,directory,width,height)
    local original,scaled,canvas
    local ok,err=pcall(function()
        original=assert(RenderImage:renderImageFile(source,false),'Cannot decode sleep image')
        local factor=math.max(width/original:getWidth(),height/original:getHeight())
        local w,h=math.ceil(original:getWidth()*factor),math.ceil(original:getHeight()*factor)
        scaled=RenderImage:scaleBlitBuffer(original,w,h,false)
        canvas=BB.new(width,height,BB.TYPE_BB8)
        canvas:fill(BB.COLOR_WHITE)
        canvas:blitFrom(scaled,0,0,math.floor((w-width)/2),math.floor((h-height)/2),width,height)
        lfs.mkdir(directory)
        canvas:writePNG(directory..'/bg.png.tmp')
        assert(os.rename(directory..'/bg.png.tmp',directory..'/bg.png'))
    end)
    if canvas then canvas:free() end
    if scaled and scaled~=original then scaled:free() end
    if original then original:free() end
    return ok,err
end
return SleepImage
