-- Build material manifest. Counts inventory items, not directional block states.
-- Water is never an order. Entities have no item count; listed separately.
local I=dofile("usb_import.lua")
local M={}
local vanilla=I.vanilla
local special={
 [12]="sand",[13]="gravel",[18]="leaves",[31]="tallgrass",
 [29]="sticky_piston",[33]="piston",[43]="double_stone_slab",[44]="stone_slab",
 [55]="redstone_wire",[75]="unlit_redstone_torch",[76]="redstone_torch",
 [77]="stone_button",[93]="unpowered_repeater",[94]="powered_repeater",
 [97]="monster_egg",[113]="nether_brick_fence",[125]="double_wooden_slab",
 [126]="wooden_slab",[160]="stained_glass_pane",[175]="double_plant",
 [188]="spruce_fence",[189]="birch_fence",[190]="jungle_fence",
 [191]="dark_oak_fence",[192]="acacia_fence",[8]="flowing_water",[9]="water",
 [181]="double_stone_slab2",[182]="stone_slab2",[204]="purpur_double_slab",[205]="purpur_slab",
}
local function material(name,m)
 local short=name and name:match("^minecraft:(.+)$")
 if not short then return nil end
 local function item(n,d,q)return "minecraft:"..n.."@"..d,q or 1 end
 if short=="air"then return false end
 if short=="water"or short=="flowing_water"then return "water",0 end
 if short=="double_stone_slab"then return item("stone_slab",m%8,2)end
 if short=="stone_slab"then return item(short,m%8)end
 if short=="double_wooden_slab"then return item("wooden_slab",m%8,2)end
 if short=="wooden_slab"then return item(short,m%8)end
 if short=="double_stone_slab2"then return item("stone_slab2",m%8,2)end
 if short=="stone_slab2"then return item(short,m%8)end
 if short=="purpur_double_slab"then return item("purpur_slab",0,2)end
 if short=="purpur_slab"then return item(short,0)end
 if short=="leaves"or short=="leaves2"or short=="log"or short=="log2"then return item(short,m%4)end
 if short=="double_plant"then
  if m>=8 then return "plant_top",0 end
  if m<=5 then return item(short,m)end
 end
 if short=="redstone_wire"then return item("redstone",0)end
 if short=="unpowered_repeater"or short=="powered_repeater"then return item("repeater",0)end
 if short=="unlit_redstone_torch"or short=="redstone_torch"then return item("redstone_torch",0)end
 if short=="piston"or short=="sticky_piston"or short=="stone_button"then return item(short,0)end
 if short=="nether_brick_fence"or short:match("_fence$")then return item(short,0)end
 if short=="stained_glass_pane"then return item(short,m)end
 if short=="monster_egg"and m<=5 then return item(short,m)end
 if short=="sand"and m<=1 then return item(short,m)end
 if short=="gravel"and m==0 then return item(short,0)end
 if short=="tallgrass"and m<=2 then return item(short,m)end
 return nil
end
function M.list(data)
 local n=I.nbt(I.gzip(data))
 assert(n.Materials=="Alpha","Use Minecraft 1.12.2 Alpha .schematic")
 local w,h,l=n.Width,n.Height,n.Length
 assert(type(w)=="number"and w>=1 and w<=4096 and h>=1 and h<=252 and l>=1 and l<=4096 and w*h*l<=32000000,"Invalid schematic dimensions")
 local count=w*h*l
 assert(type(n.Blocks)=="string"and #n.Blocks==count and type(n.Data)=="string"and #n.Data==count,"Invalid block arrays")
 assert(not n.AddBlocks or #n.AddBlocks>=math.ceil(count/2),"Invalid AddBlocks")
 assert(not n.Add or #n.Add>=count,"Invalid Add")
 local map={}
 for name,id in pairs(n.SchematicaMapping or {})do if type(id)=="number"then map[id%4096]=name end end
 for id,name in pairs(n.BlockIDs or {})do if tonumber(id)and type(name)=="string"then map[tonumber(id)]=name end end
 local defs={}
 for _,v in pairs(vanilla)do defs[v[1]]=v[2]end
 local custom={}
 if fs and fs.exists("usb_mapping.txt")then
  local f=fs.open("usb_mapping.txt","r")
  while true do local line=f.readLine();if not line then break end
   local key,item,im,bn,bm,stack=line:match("^([%w_:./-]+@%d+) ([%w_:./-]+) (%d+) ([%w_:./-]+) (%d+) (%d+) VERIFIED$")
   if key and tonumber(im)<=32767 and tonumber(bm)<=15 and tonumber(stack)>=1 and tonumber(stack)<=64 then custom[key]=item.."@"..im end
  end;f.close()
 end
 local tally,unknown,cache={}, {},{}
 local water,plantTop,total=0,0,0
 for i=1,count do
  local id,meta=n.Blocks:byte(i),n.Data:byte(i)%16
  if n.AddBlocks then local v=n.AddBlocks:byte(math.floor((i-1)/2)+1)
   local hi=(n.SchematicaMapping and i%2==1 or not n.SchematicaMapping and i%2==0)and math.floor(v/16)or v%16
   id=id+hi*256
  elseif n.Add then id=id+(n.Add:byte(i)%16)*256 end
  local ck=id*16+meta
  local a=cache[ck]
  if not a then
   local v=vanilla[id];local name=map[id]or(v and v[1])or(special[id]and "minecraft:"..special[id])
   local k,q
   if id==0 then k=false
   else
    k,q=material(name,meta)
    if k==nil and name and defs[name]and defs[name][meta]then k,q=name.."@"..meta,1 end
    if k==nil then k=custom[(name or tostring(id)).."@"..meta];q=1 end
    if k==nil then k="unknown:"..(name or id).."@"..meta;q=1 end
   end
   a={k=k,q=q or 0};cache[ck]=a
  end
  if a.k=="water"then water=water+1
  elseif a.k=="plant_top"then plantTop=plantTop+1
  elseif a.k and a.k:sub(1,8)=="unknown:"then unknown[a.k]=(unknown[a.k]or 0)+1
  elseif a.k then tally[a.k]=(tally[a.k]or 0)+a.q;total=total+a.q end
  if i%16384==0 then sleep(0)end
 end
 local keys={};for k in pairs(tally)do keys[#keys+1]=k end;table.sort(keys)
 local report={("Dimensions: %dx%dx%d; %d item types; %d items"):format(w,h,l,#keys,total),
  ("Water ignored: %d blocks; upper halves of double plants: %d; entities excluded: %d; tile entity contents excluded: %d"):format(water,plantTop,#(n.Entities or {}),#(n.TileEntities or {}))}
 for k,q in pairs(unknown)do report[#report+1]=k.." x "..q end
 if next(unknown)then error("Unresolved material mappings:\n"..table.concat(report,"\n"),0)end
 local lines={"USB-MATERIALS1"};for _,k in ipairs(keys)do lines[#lines+1]=k.." "..tally[k]end
 return table.concat(lines,"\n").."\n",table.concat(report,"\n"),tally
end
return M
