-- Universal Schematic Builder: bounded GZIP / NBT / Alpha schematic decoder
local I={}
local vanilla={
[1]={"minecraft:stone",{[0]=true,[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true}},
[2]={"minecraft:grass",{[0]=true}},
[3]={"minecraft:dirt",{[0]=true,[1]=true,[2]=true}},
[4]={"minecraft:cobblestone",{[0]=true}},
[5]={"minecraft:planks",{[0]=true,[1]=true,[2]=true,[3]=true,[4]=true,[5]=true}},
[14]={"minecraft:gold_ore",{[0]=true}},
[15]={"minecraft:iron_ore",{[0]=true}},
[16]={"minecraft:coal_ore",{[0]=true}},
[17]={"minecraft:log",{[0]=true,[1]=true,[2]=true,[3]=true}},
[19]={"minecraft:sponge",{[0]=true,[1]=true}},
[20]={"minecraft:glass",{[0]=true}},
[21]={"minecraft:lapis_ore",{[0]=true}},
[22]={"minecraft:lapis_block",{[0]=true}},
[24]={"minecraft:sandstone",{[0]=true,[1]=true,[2]=true}},
[35]={"minecraft:wool",{[0]=true,[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[11]=true,[12]=true,[13]=true,[14]=true,[15]=true}},
[41]={"minecraft:gold_block",{[0]=true}},
[42]={"minecraft:iron_block",{[0]=true}},
[45]={"minecraft:brick_block",{[0]=true}},
[47]={"minecraft:bookshelf",{[0]=true}},
[48]={"minecraft:mossy_cobblestone",{[0]=true}},
[49]={"minecraft:obsidian",{[0]=true}},
[56]={"minecraft:diamond_ore",{[0]=true}},
[57]={"minecraft:diamond_block",{[0]=true}},
[73]={"minecraft:redstone_ore",{[0]=true}},
[79]={"minecraft:ice",{[0]=true}},
[80]={"minecraft:snow",{[0]=true}},
[82]={"minecraft:clay",{[0]=true}},
[87]={"minecraft:netherrack",{[0]=true}},
[88]={"minecraft:soul_sand",{[0]=true}},
[89]={"minecraft:glowstone",{[0]=true}},
[95]={"minecraft:stained_glass",{[0]=true,[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[11]=true,[12]=true,[13]=true,[14]=true,[15]=true}},
[98]={"minecraft:stonebrick",{[0]=true,[1]=true,[2]=true,[3]=true}},
[103]={"minecraft:melon_block",{[0]=true}},
[110]={"minecraft:mycelium",{[0]=true}},
[112]={"minecraft:nether_brick",{[0]=true}},
[121]={"minecraft:end_stone",{[0]=true}},
[129]={"minecraft:emerald_ore",{[0]=true}},
[133]={"minecraft:emerald_block",{[0]=true}},
[152]={"minecraft:redstone_block",{[0]=true}},
[153]={"minecraft:quartz_ore",{[0]=true}},
[155]={"minecraft:quartz_block",{[0]=true,[1]=true,[2]=true}},
[159]={"minecraft:stained_hardened_clay",{[0]=true,[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[11]=true,[12]=true,[13]=true,[14]=true,[15]=true}},
[162]={"minecraft:log2",{[0]=true,[1]=true}},
[165]={"minecraft:slime",{[0]=true}},
[168]={"minecraft:prismarine",{[0]=true,[1]=true,[2]=true}},
[169]={"minecraft:sea_lantern",{[0]=true}},
[172]={"minecraft:hardened_clay",{[0]=true}},
[173]={"minecraft:coal_block",{[0]=true}},
[174]={"minecraft:packed_ice",{[0]=true}},
[179]={"minecraft:red_sandstone",{[0]=true,[1]=true,[2]=true}},
[201]={"minecraft:purpur_block",{[0]=true}},
[202]={"minecraft:purpur_pillar",{[0]=true}},
[206]={"minecraft:end_bricks",{[0]=true}},
[213]={"minecraft:magma",{[0]=true}},
[214]={"minecraft:nether_wart_block",{[0]=true}},
[215]={"minecraft:red_nether_brick",{[0]=true}},
[216]={"minecraft:bone_block",{[0]=true}},
[251]={"minecraft:concrete",{[0]=true,[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[11]=true,[12]=true,[13]=true,[14]=true,[15]=true}},
}
local byname={};for _,v in pairs(vanilla)do byname[v[1]]=v[2]end
local function gzip(input)
 if input:sub(1,2)~="\31\139"then return input end
 assert(input:byte(3)==8 and #input>=18,"Invalid GZIP")
 local flags=input:byte(4);assert(flags<32,"Unsupported GZIP flags")
 local function flag(n)return math.floor(flags/n)%2==1 end
 local pos=11
 if flag(4)then local a,b=input:byte(pos,pos+1);assert(b,"Truncated gzip extra");pos=pos+2+a+256*b end
 for _,f in ipairs({8,16})do if flag(f)then pos=assert(input:find("\0",pos,true),"Truncated gzip header")+1 end end
 if flag(2)then pos=pos+2 end
 local limit=#input-8;assert(pos<=limit,"Truncated GZIP body")
 local acc,nb=0,0
 local function bits(n)
  while nb<n do assert(pos<=limit,"Truncated DEFLATE");acc=acc+input:byte(pos)*2^nb;pos=pos+1;nb=nb+8 end
  local t=acc%2^n;acc=math.floor(acc/2^n);nb=nb-n;return t
 end
 local function tree(lens)
  local count,nextc,t={}, {},{}
  local max=0;for _,l in ipairs(lens)do assert(l>=0 and l<=15);if l>0 then count[l]=(count[l]or 0)+1;max=math.max(max,l)end end
  local code=0
  for l=1,max do code=(code+(count[l-1]or 0))*2;nextc[l]=code;t[l]={};assert(code+(count[l]or 0)<=2^l,"Oversubscribed Huffman tree")end
  for i,l in ipairs(lens)do if l>0 then
   local c=nextc[l];nextc[l]=c+1;local r=0;for _=1,l do r=r*2+c%2;c=math.floor(c/2)end;t[l][r]=i-1
  end end
  return {t=t,max=max}
 end
 local function decode(t)
  local c=0;for l=1,t.max do c=c+bits(1)*2^(l-1);local v=t.t[l][c];if v~=nil then return v end end;error("Invalid Huffman code")
 end
 local fixed={};for i=0,287 do fixed[i+1]=i<=143 and 8 or i<=255 and 9 or i<=279 and 7 or 8 end
 local dd={};for i=1,32 do dd[i]=5 end
 local fl,fd=tree(fixed),tree(dd)
 local order={16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}
 local lengthBase={3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258}
 local lengthExtra={0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0}
 local distanceBase={1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577}
 local distanceExtra={0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13}
 local ring,buf,out={}, {},{};local size=0
 local B=bit32 or bit
 local xor=B and B.bxor;local shr=B and (B.rshift or B.brshift)
 assert(xor and shr,"GZIP decoder requires ComputerCraft bit32 or bit API")
 local crcTab={}
 for i=0,255 do local c=i;for _=1,8 do if c%2==1 then c=xor(shr(c,1),3988292384)else c=shr(c,1)end end;crcTab[i]=c end
 local crc=4294967295
 local function emit(v)
  size=size+1;assert(size<=64*1024*1024,"Uncompressed schematic too large")
  ring[(size-1)%32768]=v;buf[#buf+1]=string.char(v)
  crc=xor(shr(crc,8),crcTab[xor(crc,v)%256])
  if #buf>=8192 then out[#out+1]=table.concat(buf);buf={};sleep(0)end
 end
 local final
 repeat
  final=bits(1)==1;local typ=bits(2)
  if typ==0 then
   bits(nb%8);local len=bits(16);local check=bits(16);assert(len+check==65535,"Bad stored block")
   for _=1,len do emit(bits(8))end
  else
   local lt,dt=fl,fd
   if typ==2 then
    local nl,nd,nc=bits(5)+257,bits(5)+1,bits(4)+4
    local cl={};for i=1,19 do cl[i]=0 end
    for i=1,nc do cl[order[i]+1]=bits(3)end
    local ct=tree(cl);local lens={}
    while #lens<nl+nd do
     local v=decode(ct)
     if v<=15 then lens[#lens+1]=v
     else local n,value
      if v==16 then assert(#lens>0,"Invalid repeat");n=bits(2)+3;value=lens[#lens]
      elseif v==17 then n=bits(3)+3;value=0
      elseif v==18 then n=bits(7)+11;value=0 else error("Invalid length code")end
      assert(#lens+n<=nl+nd,"Length repeat overflow");for _=1,n do lens[#lens+1]=value end
     end
    end
    local ll,dl={},{};for i=1,nl do ll[i]=lens[i]end;for i=1,nd do dl[i]=lens[nl+i]end
    assert(ll[257]>0,"Missing end-of-block");lt,dt=tree(ll),tree(dl)
   else assert(typ==1,"Reserved DEFLATE block type")end
   while true do
    local v=decode(lt)
    if v<256 then emit(v)
    elseif v==256 then break
    else
     local i=v-256;assert(lengthBase[i],"Invalid length")
     local n=lengthBase[i]+bits(lengthExtra[i]);local d=decode(dt)+1;assert(distanceBase[d],"Invalid distance")
     local dist=distanceBase[d]+bits(distanceExtra[d]);assert(dist<=size and dist<=32768,"Invalid back-reference")
     for _=1,n do emit(ring[(size-dist)%32768])end
    end
   end
  end
 until final
 out[#out+1]=table.concat(buf)
 local function le(i)local a,b,c,d=input:byte(i,i+3);return a+256*b+65536*c+16777216*d end
 assert(size%4294967296==le(#input-3),"GZIP length mismatch")
 assert(xor(crc,4294967295)%4294967296==le(#input-7),"GZIP CRC mismatch")
 return table.concat(out)
end
local function nbt(s)
 local pos=1
 local function raw(n)assert(n>=0 and n<=#s-pos+1,"Truncated NBT");local v=s:sub(pos,pos+n-1);pos=pos+n;return v end
 local function byte()assert(pos<=#s,"Truncated NBT");local b=s:byte(pos);pos=pos+1;return b end
 local function u(n)local v=0;for _=1,n do v=v*256+byte()end;return v end
 local function sint(n)local v=u(n);local half=2^(n*8-1);if v>=half then return v-2*half end;return v end
 local function str()return raw(u(2))end
 local parse
 parse=function(t,d)
  assert(d<64,"NBT nesting limit")
  if t==1 then return sint(1)elseif t==2 then return sint(2)elseif t==3 then return sint(4)
  elseif t==4 or t==6 then raw(8);return 0 elseif t==5 then raw(4);return 0
  elseif t==7 then return raw(sint(4))elseif t==8 then return str()
  elseif t==9 then
   local k,n=byte(),sint(4);assert(n>=0 and n<=100000 and(k~=0 or n==0),"Invalid NBT list")
   local a={};for i=1,n do a[i]=parse(k,d+1);if i%4096==0 then sleep(0)end end;return a
  elseif t==10 then
   local a={};while true do local k=byte();if k==0 then return a end;local n=str();assert(a[n]==nil,"Duplicate NBT key");a[n]=parse(k,d+1)end
  elseif t==11 or t==12 then return raw(sint(4)*(t==11 and 4 or 8))end
  error("Unknown NBT tag "..t)
 end
 assert(byte()==10,"Not an NBT compound");str();return parse(10,0)
end
local function word(x)return string.char(math.floor(x/256),x%256)end
function I.convert(data,opts)
 opts=opts or {}
 local n=nbt(gzip(data))
 assert(n.Materials=="Alpha","Use Minecraft 1.12.2 Alpha .schematic, not modern .schem/.litematic")
 local w,h,l=n.Width,n.Height,n.Length
 assert(type(w)=="number"and w>=1 and w<=4096 and h>=1 and h<=252 and l>=1 and l<=4096 and w*h*l<=32000000,"Invalid schematic dimensions")
 local count=w*h*l
 assert(type(n.Blocks)=="string"and #n.Blocks==count and type(n.Data)=="string"and #n.Data==count,"Invalid block arrays")
 assert(not n.AddBlocks or #n.AddBlocks>=math.ceil(count/2),"Invalid AddBlocks")
 assert(not n.Add or #n.Add>=count,"Invalid Add array")
 local map={};for name,id in pairs(n.SchematicaMapping or {})do if type(id)=="number"then map[id%4096]=name end end
 for id,name in pairs(n.BlockIDs or {})do if tonumber(id)and type(name)=="string"then map[tonumber(id)]=name end end
 local tile={};for _,v in ipairs(n.TileEntities or {})do tile[tostring(v.x)..":"..tostring(v.y)..":"..tostring(v.z)]=true end
 local unresolved,unsupported,palette,lookup,runs,cache={},0,{}, {},{},{}
 local water,advanced=0,false
 local custom={}
 if fs and fs.exists("usb_mapping.txt")then
  local f=fs.open("usb_mapping.txt","r")
  while true do local line=f.readLine();if not line then break end
   local key,item,im,bn,bm,stack=line:match("^([%w_:./-]+@%d+) ([%w_:./-]+) (%d+) ([%w_:./-]+) (%d+) (%d+) VERIFIED$")
   if key then im,bm,stack=tonumber(im),tonumber(bm),tonumber(stack);assert(im<=32767 and bm<=15 and stack>=1 and stack<=64,"Bad custom mapping");custom[key]={item,im,bn,bm,stack}end
  end;f.close()
 end
 local function identify(id,meta)
  local k=id*16+meta;if cache[k]~=nil then return cache[k]end
  local special={[8]="flowing_water",[9]="water",[12]="sand",[13]="gravel",[18]="leaves",[162]="leaves2",[97]="monster_egg",[43]="double_stone_slab",[44]="stone_slab",[125]="double_wooden_slab",[126]="wooden_slab",[113]="nether_brick_fence",[160]="stained_glass_pane",[188]="spruce_fence",[189]="birch_fence",[190]="jungle_fence",[191]="dark_oak_fence",[192]="acacia_fence"}
  local name=map[id]or(vanilla[id]and vanilla[id][1])or(special[id]and "minecraft:"..special[id])
  local result
  if id==0 or name=="minecraft:air"then result=0
  elseif opts.waterless and (name=="minecraft:water"or name=="minecraft:flowing_water")then result=-2
  else
   local v=name and byname[name]
   local a=v and v[meta]and {name,meta,name,meta,64}or custom[(name or tostring(id)).."@"..meta]
   if not a and name and name:match("^minecraft:")then
    if name=="minecraft:double_stone_slab"and meta<8 then a={"minecraft:stone_slab",meta,name,meta,64,2,"double"}
    elseif name=="minecraft:double_wooden_slab"and meta<6 then a={"minecraft:wooden_slab",meta,name,meta,64,2,"double"}
    elseif (name=="minecraft:stone_slab"and meta<8)or(name=="minecraft:wooden_slab"and meta<6)or name=="minecraft:stained_glass_pane"or(name:match("_fence$")and meta==0)or(name=="minecraft:monster_egg"and meta<=5)then a={name,meta,name,meta,64}
    elseif name=="minecraft:leaves"or name=="minecraft:leaves2"then a={name,meta%4,name,meta%4+4,64,1,"leaf"}
    elseif (name=="minecraft:sand"and meta<2)or(name=="minecraft:gravel"and meta==0)then a={name,meta,name,meta,64,1,"gravity"}end
   end
   if a then
    if #a>5 then advanced=true end
    local key=table.concat(a," ");result=lookup[key]
    if not result then palette[#palette+1]=a;result=#palette;lookup[key]=result end
   else result=-1 end
  end
  cache[k]=result;return result
 end
 local total=0
 for y=0,h-1 do
  for z=0,l-1 do
   local last,start,len=0,0,0
   local function emit()
    if len>0 then runs[#runs+1]=word(start)..word(z)..string.char(y,len)..word(last)end
   end
   for x=0,w-1 do
    local i=x+(y*l+z)*w+1;local id=n.Blocks:byte(i);local meta=n.Data:byte(i)%16
    if n.AddBlocks then local v=n.AddBlocks:byte(math.floor((i-1)/2)+1)
     local hi=(n.SchematicaMapping and i%2==1 or not n.SchematicaMapping and i%2==0)and math.floor(v/16)or v%16
     id=id+hi*256
    elseif n.Add then id=id+(n.Add:byte(i)%16)*256 end
    local p=identify(id,meta)
    if next(tile)and tile[x..":"..y..":"..z]then p=-1 end
    if p==-2 then water=water+1;p=0
    elseif p<0 then local key=(map[id]or(vanilla[id]and vanilla[id][1])or "numeric:"..id).."@"..meta
     unresolved[key]=(unresolved[key]or 0)+1;unsupported=unsupported+1;p=0
    elseif p>0 then total=total+1 end
    if p>0 and p==last and len<255 then len=len+1 else emit();start=x;last=p;len=p>0 and 1 or 0 end
   end;emit()
   if z%16==0 then sleep(0)end
  end
 end
 local entities=#(n.Entities or {})
 if unsupported>0 or(entities>0 and not opts.waterless)then
  local lines={"Unsupported blocks: "..unsupported.." | entities: "..entities,opts.structural and "STRUCTURAL-ONLY: explicitly excluded unsupported blocks; finish separately."or"No project written. Unsupported objects must be resolved first."}
  for k,q in pairs(unresolved)do lines[#lines+1]=k.." x "..q end
  if fs then local f=fs.open("usb_import_report.txt","w");if f then f.write(table.concat(lines,"\n"));f.close()end end
  if not opts.structural then error(lines[1]..". See usb_import_report.txt; no silent substitutions.")end
 end
 assert(total>0 and #palette<=65535,"No supported blocks / palette too large")
 local header={advanced and "USB2"or"USB1",("%d %d %d %d %d"):format(w,h,l,#palette,total)}
 for _,a in ipairs(palette)do
  if advanced and #a==5 then a[6]=1;a[7]="block"end
  header[#header+1]=table.concat(a," ")
 end
 local out=table.concat(header,"\n").."\n"..table.concat(runs)
 assert(#out<=650000,"Plan exceeds 650 KB; split into smaller projects")
 return out,("Converted %d blocks (%dx%dx%d); ignored %d water blocks and %d non-block entities. %d unsupported blocks explicitly excluded."):format(total,w,h,l,water,opts.waterless and entities or 0,opts.structural and unsupported or 0)
end
I.gzip=gzip
I.nbt=nbt
I.vanilla=vanilla
return I
