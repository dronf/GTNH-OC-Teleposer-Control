"""Render the touch UI with example data. Run from the repository root with Pillow and lupa."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from lupa.lua52 import LuaRuntime
out = Path('docs/touch-interface-124.png')
lua=LuaRuntime()
im=Image.new('RGB',(1000,1000),'#101820');d=ImageDraw.Draw(im)
for face in ('consola.ttf', 'DejaVuSansMono.ttf', 'LiberationMono-Regular.ttf'):
    try:
        font=ImageFont.truetype(face,16)
        break
    except OSError:
        continue
else:
    raise RuntimeError('Install a monospace font such as DejaVu Sans Mono')
colors={'bg':0x101820,'fg':0xFFFFFF}
def color(n): return ((int(n)>>16)&255,(int(n)>>8)&255,int(n)&255)
def fill(x,y,w,h,ch): d.rectangle(((int(x)-1)*10,(int(y)-1)*20,(int(x+w)-1)*10-1,(int(y+h)-1)*20-1),fill=color(colors['bg']))
def put(x,y,s): d.text(((int(x)-1)*10,(int(y)-1)*20),s,font=font,fill=color(colors['fg']))
lua.globals().setbg=lambda n:colors.update(bg=n)
lua.globals().setfg=lambda n:colors.update(fg=n)
lua.globals().fill=fill;lua.globals().put=put
lua.execute('''
package.preload.component=function() return {proxy=function()return {isPrecise=function()return false end,setPrecise=function()end}end,
 gpu={maxResolution=function() return 160,50 end,getScreen=function()return 'wall' end,
 setResolution=function(w,h)assert(w==100 and h==50)end,setBackground=setbg,setForeground=setfg,fill=fill,set=put}} end
package.preload.event=function() return {} end
package.preload.computer=function() return {} end
package.preload.unicode=function() return {wlen=string.len,len=string.len,sub=string.sub} end
local names={'Main Base','Factory','Blood Altar','Storage','Processing','Power Plant','Oil Field','Quarry','Tree Farm','Crop Farm','Spaceport','Moon Base','Mars Base','Asteroid Mine','Nether Hub','End Portal','Village','Trading Hall','Thaumcraft','Botania','Mob Farm','Reactor','Workshop','Home','Titan','Venus','Oberon','Europa','Io','Haumea','Miranda','Enceladus','Pluto','Triton','Callisto','Asteroids'}
local controller={telepositionFocuses={},hidden=0,blocked=0,duplicate=0}
local config={colors={Industry=0x276750, Space=0x554582, Outpost=0x854E2A}}
local categories={[2]='Industry',[4]='Industry',[5]='Industry',[6]='Industry',
  [7]='Outpost',[8]='Outpost',[11]='Space',[12]='Space',[13]='Space',
  [14]='Space',[17]='Outpost',[18]='Outpost',[22]='Industry',[23]='Industry'}
for i=1,54 do controller.telepositionFocuses[i]={name=names[i] or ('Destination '..i),
  area=(i==25 or i==26) and 3 or 1,slot=i,favorite=i<=3,category=categories[i]} end
local view=require('src.touch-ui'):new(controller,config,dofile('version.lua').programVersion)
view:init()
view:draw({page=1,pages=2,status='Touch a destination to teleport'})
''')
im.save(out)
print(out)
