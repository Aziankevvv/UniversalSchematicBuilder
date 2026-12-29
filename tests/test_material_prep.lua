STORAGE_TEST=true
sleep=function()end
local function readfile(p)local f=assert(io.open(p,'rb'));local s=f:read('*a');f:close();return s end
local fixture={
 ["manifest.txt"]="USB-MATERIALS1\ntest:a@0 1024\ntest:b@0 1024\ntest:final@0 512\ntest:raw_a@0 300\ntest:raw_b@0 300\ntest:bad@0 1000\n",
 ["storage_config"]="mock",
 ["storage_recipes.db"]="test:a@0|1|A|test:raw_a@0;-;-;-;-;-;-;-;-\ntest:b@0|1|B|test:raw_b@0;-;-;-;-;-;-;-;-\ntest:final@0|1|Final|test:a@0;-;-;test:b@0;-;-;-;-;-\ntest:bad@0|1|Bad|test:raw_a@0;-;-;test:unavailable@0;-;-;-;-;-\n"
}
local function exists(p)if fixture[p]then return true end;local h=io.open(p,'rb');if h then h:close();return true end;return false end
fs={exists=exists,isDir=function()return false end,getSize=function(p)return #(fixture[p]or readfile(p))end,open=function(p,m)
 local data=fixture[p]or readfile(p);local at=1
 return {readLine=function()if at>#data then return nil end;local i=data:find('\n',at,true)or (#data+1);local l=data:sub(at,i-1);at=i+1;return l end,readAll=function()return data end,close=function()end}
end}
local inv={store={},provider={},out={}}
local function put(ch,slot,name,n,damage)inv[ch][slot]={name=name,damage=damage or 0,count=n}end
for i=1,32 do put('provider',i,'test:raw_a',64);put('provider',i+32,'test:raw_b',64)end
put('provider',65,'test:bad',7)
local workers={}
for i=1,4 do local name='turtle_'..i;inv[name]={};workers[i]={name=name,id=i}end
local config={stores={'store','provider'},workBuffer='store',output='out',workers=workers}
textutils={unserialize=function(s)assert(s=='mock');return config end}
local function list(ch)local t={}for slot,item in pairs(inv[ch])do t[slot]={name=item.name,count=item.count,damage=item.damage}end;return t end
local moves,crafts=0,0
local function push(ch,dest,slot,amount,to)
 local a=inv[ch][slot];if not a then return 0 end
 local moved=0;local max=dest:find('turtle') and 16 or 400
 for i=1,max do
  local j=to or i;local b=inv[dest][j]
  if not b or(b.name==a.name and b.damage==a.damage and b.count<64)then
   local qty=math.min(amount-moved,a.count,64-(b and b.count or 0))
   if qty>0 then
    if not b then put(dest,j,a.name,qty,a.damage)else b.count=b.count+qty end
    a.count=a.count-qty;moved=moved+qty
    if a.count==0 then inv[ch][slot]=nil;break end
   end
  end
  if to or moved>=amount then break end
 end
 moves=moves+moved;return moved
end
peripheral={wrap=function(side)if side=='left'then return {isWireless=function()return false end}end end,isPresent=function(ch)return inv[ch]~=nil end,call=function(ch,m,...)
 if m=='list'then assert(not ch:find('turtle'));return list(ch)
 elseif m=='getID'then return tonumber(ch:match('%d+'))
 elseif m=='getItemMeta'then return {maxCount=64,displayName=inv[ch][...].name,ores={}}
 elseif m=='pushItems'then assert(not ch:find('turtle'));return push(ch,...)
 elseif m=='pullItems'then local from,slot,n,to=...;assert(not ch:find('turtle'));return push(from,ch,slot,n,to)end
 error(m)
end}
os.getComputerID=function()return 999 end;os.epoch=function()return 123000 end
local replies={};local waveMax,pending=0,0
rednet={close=function()end,open=function()end,send=function(id,msg,proto)
 local reply={token=msg.token,ok=true,version='1.2',counted=true,countedBatch=true}
 if msg.op=='craft'then
  local ch='turtle_'..id;local li=list(ch);local kind
  if li[1]and li[1].name=='test:raw_a'then kind='test:a'
  elseif li[1]and li[1].name=='test:raw_b'then kind='test:b'
  elseif li[1]and li[5]and li[1].name=='test:a'and li[5].name=='test:b'then kind='test:final'
  else error('unrecognized recipe')end
  for sl,it in pairs(li)do assert(msg.slots[sl]==it.name..'@'..it.damage);assert(it.count==msg.n)end
  inv[ch]={};local n=msg.n;local i=1
  while n>0 do local count=math.min(n,64);put(ch,i,kind,count);n=n-count;i=i+1 end
  crafts=crafts+msg.n;pending=pending+1;waveMax=math.max(waveMax,pending)
 end
 reply.inventory=list('turtle_'..id);replies[#replies+1]={id,reply,msg.op};return true
end,receive=function()
 local r=table.remove(replies,1);if not r then return nil end
 if r[3]=='craft'then pending=math.max(0,pending-1)end;return r[1],r[2]
end}
local originalPrint=print;local log={};print=function(...)local t={};for i=1,select('#',...)do t[i]=tostring(select(i,...))end;log[#log+1]=table.concat(t,' ')end
write=function(s)print(s)end;read=function()return 'NO'end
local function run(mode)return assert(loadfile('storage.lua'))('materials','manifest.txt',mode).main()end
run('PLAN');assert(moves==0 and crafts==0,'PLAN moved or crafted')
run('PREPARE');assert(moves==0 and crafts==0,'cancelled PREPARE moved or crafted')
read=function()return 'YES'end
run('PREPARE')
assert(waveMax==4,'workers: '..waveMax)
local counts={}
for _,ch in ipairs(config.stores)do for _,it in pairs(inv[ch])do counts[it.name]=(counts[it.name]or 0)+it.count end end
assert(counts['test:a']==1024 and counts['test:b']==1024 and counts['test:final']==512)
assert(counts['test:bad']==7 and counts['test:raw_a']==512 and counts['test:raw_b']==512)
assert(not next(inv.out),'unexpected output-chest delivery')
for _,w in ipairs(workers)do assert(not next(inv[w.name]),'dirty worker')end
local before=crafts;run('PREPARE');assert(crafts==before,'rerun recrafted existing stock')
-- Plan a 207,416-item order without depending on the 100k UI cap.
local S=assert(loadfile('storage.lua'))()
local r={['minecraft:snow@0']={{count=1,grid={[1]={'minecraft:snowball@0'},[2]={'minecraft:snowball@0'},[4]={'minecraft:snowball@0'},[5]={'minecraft:snowball@0'}}}}}
S.setConfig(config,r,{})
local plan,targets,unavailable,rounds=S.materialPrep.plan({['minecraft:snow@0']=207416,['minecraft:snowball@0']=100},{counts={['minecraft:snowball@0']=830000,['minecraft:snow@0']=10},tag={},limits={},lpCounts={}})
assert(#plan==1 and rounds==207406 and plan[1].rounds==207406 and not next(unavailable))
assert(targets['minecraft:snow@0'].planned==207406 and targets['minecraft:snowball@0'].have==100)
for _,bad in ipairs({'USB1\nx:y@0 1\n','USB-MATERIALS1\nx:y@-1 1\n','USB-MATERIALS1\nx:y@0 1\nx:y@00 1\n','USB-MATERIALS1\nx:y@0 0\n','USB-MATERIALS1\nx:y@0 100000001\n','USB-MATERIALS1\nx:y@0 1; shell.run()\n'})do
 assert(not pcall(S.materialPrep.parse,bad),'accepted malformed manifest: '..bad)
end
local req=S.materialPrep.readSource('modern-buildingSquared.schematic')
assert(req['minecraft:snow@0']==207416 and req['minecraft:stone_slab@0']==205934 and not req['minecraft:water@0'])
local total,types=0,0;for _,q in pairs(req)do total=total+q;types=types+1 end;assert(total==526485 and types==52)
-- Verify URL mode fetches raw schematic without executing source text.
http={get=function(url,headers,binary)assert(binary and url=='https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/modern-buildingSquared.schematic');return {readAll=function()return readfile('modern-buildingSquared.schematic')end,close=function()end}end}
local fetched=S.materialPrep.readSource('https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/modern-buildingSquared.schematic')
for k,n in pairs(req)do assert(fetched[k]==n)end
assert(not pcall(S.materialPrep.readSource,'https://github.com/x/y/file.schematic'))
print=originalPrint
for _,s in ipairs(log)do if s:find('MISSING')or s:find('UNAVAILABLE')or s:find('VERIFIED')then originalPrint(s)end end
originalPrint('PASS: CLI PLAN/cancel nonmutating; PREPARE four workers; preserve all final stock; skip unavailable inputs; idempotent rerun; >100k exact plan; malformed manifest rejected; direct actual schematic / raw URL exact 52 types, 526485 item units.')
