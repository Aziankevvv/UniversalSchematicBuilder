-- Real host + worker programs in a deterministic ComputerCraft/physical mock.
local function cp(v)if type(v)~="table"then return v end;local o={};for k,x in pairs(v)do o[k]=cp(x)end;return o end
local function strict(v,seen)
 if type(v)=="table"then seen=seen or{};assert(not seen[v],"Cannot serialize table with recursive entries");seen[v]=true
  local t={"{"};for k,x in pairs(v)do t[#t+1]="["..strict(k,seen).."]="..strict(x,seen)..","end;t[#t+1]="}";return table.concat(t)
 elseif type(v)=="string"then return string.format("%q",v)else return tostring(v)end
end
local function read(p)local f=assert(io.open(p,"rb"));local s=f:read("*a");f:close();return s end
local function pos(x,y,z)return {x=x,y=y,z=z}end
local function key(p)return p.x..","..p.y..","..p.z end
local function item(n,m,q)return {name=n,damage=m,count=q}end
local function match(a,b)return a and b and a.name==b.name and a.damage==b.damage end
local now=0;local host,hostEnv;local hostID=42
local world,occupancy,turtles,docks={},{},{},{}
local stocks={dock1={},dock2={},stock={}}
local ids={43,44};local parks={[43]=pos(-44,8,-2),[44]=pos(-42,8,-2)}
local ds={{name="dock1",pos=pos(-44,4,0)},{name="dock2",pos=pos(-42,4,0)}}
for _,d in ipairs(ds)do local k=key(pos(d.pos.x,d.pos.y-1,d.pos.z));world[k]=item("chest",0,1);docks[k]=d.name end
local expected,placed,transfers,crashed,hostRestart= {},0,0,false,false
local large=false
local dug,digCrash=0,false
local planBytes=[[USB2
3 3 1 2 5
minecraft:quartz_block 0 minecraft:quartz_block 0 64 1 block
minecraft:stone_slab 0 minecraft:double_stone_slab 0 64 2 double
]]..string.char(0,0,0,0,0,1,0,1)..string.char(0,2,0,0,0,1,0,1)..string.char(0,0,0,0,1,1,0,1)..string.char(0,1,0,0,1,1,0,2)..string.char(0,0,0,0,2,1,0,1)
if large then
 -- 64 distinct X strips within a single five-chunk area; each has one block.
 ids={};parks={};ds={};world={};docks={};stocks={stock={}}
 for i=1,64 do local id=42+i;ids[i]=id;parks[id]=pos(-36+2*((i-1)%16),8,-10+2*math.floor((i-1)/16))end
 for i=1,16 do local d={name="dock"..i,pos=pos(-36+i-1,4,0)};ds[i]=d;stocks[d.name]={};local k=key(pos(d.pos.x,d.pos.y-1,d.pos.z));world[k]=item("chest",0,1);docks[k]=d.name end
 planBytes=[[USB1
64 1 1 1 64
minecraft:stone 0 minecraft:stone 0 64
]]..string.char(0,0,0,0,0,64,0,1)
end
local function env(id)
 local e=setmetatable({}, {__index=_G});e._G=e
 local fsdata={};e.files=fsdata
 e.textutils={serialize=strict,unserialize=function(s)local f=load("return "..s);return f and f()end}
 e.fs={exists=function(n)return fsdata[n]~=nil end,delete=function(n)fsdata[n]=nil end,move=function(a,b)assert(fsdata[a]);assert(not fsdata[b]);fsdata[b]=fsdata[a];fsdata[a]=nil end}
 e.fs.open=function(n,m)
  if m:sub(1,1)=="r"and not fsdata[n]then return nil end
  local buf=m:sub(1,1)=="r"and fsdata[n]or""
  return {readAll=function()return buf end,write=function(s)buf=buf..s end,close=function()if m:sub(1,1)=="w"then fsdata[n]=buf end end}
 end
 e.os=setmetatable({getComputerID=function()return id end,setComputerLabel=function()end,clock=function()return now end,epoch=function()return math.floor(now*1000)end},{__index=os})
 e.sleep=function()if id~=hostID then coroutine.yield("SLEEP")end end
 e.print=function(...)if id~=hostID then local t=turtles[id];if t then t.last=table.concat({...}," ")end end end
 e.term={clear=function()end,setCursorPos=function()end}
 e.peripheral={
  getType=function(s)return s=="left"and"modem"or nil end,
  wrap=function()return {isWireless=function()return true end}end,
  find=function()return nil end,
  call=function(n,m,...)
   if m=="size"then return n=="stock"and 200 or 108 end
   if m=="list"then return cp(assert(stocks[n]))end
   if m=="pushItems"then
    assert(id==hostID);local dst,slot,count,to=...;local a=stocks[n][slot];if not a then return 0 end
    local b=stocks[dst][to]
    if b and not match(a,b)then return 0 end
    local q=math.min(count,a.count,64-(b and b.count or 0));if q<=0 then return 0 end
    if not b then b=item(a.name,a.damage,0);stocks[dst][to]=b end
    b.count=b.count+q;a.count=a.count-q;if a.count==0 then stocks[n][slot]=nil end;transfers=transfers+1;return q
   end;error(m)
  end
 }
 e.dofile=function(n)return assert(loadfile(n,"t",e))()end
 e.rednet={open=function()end,send=function(to,m,proto)
  strict(m)
  if id==hostID then turtles[to].queue[#turtles[to].queue+1]=cp(m)
  else host.handle(id,cp(m))end
 end,receive=function()
  local t=turtles[id]
  if #t.queue>0 then return hostID,table.remove(t.queue,1)end
  if t.setup then return nil end
  coroutine.yield("RECV")
  if #t.queue>0 then return hostID,table.remove(t.queue,1)end
 end}
 return e
end
hostEnv=env(hostID)
local C=hostEnv.dofile("usb_common.lua")
local P=C.parse(planBytes);local placement={x=0,y=4,z=0,rot=0,mirror=false,repair=true}
local plan=C.plan(P,placement)
for _,t in ipairs(plan)do for _,b in ipairs(t.points)do local k=key(b);assert(not expected[k]);local p=P.palette[b.k];expected[k]=item(p.block,p.blockmeta,1)end end
world[key(pos(0,6,0))]=item("minecraft:quartz_block",0,1)
world[key(pos(0,5,0))]=item("minecraft:dirt",0,1)
world[key(pos(2,4,0))]=item("minecraft:quartz_block",0,1)
local sidx=1
for k,count in pairs(P.counts)do local n,m=k:match("^(.*)@(%d+)$");stocks.stock[sidx]=item(n,tonumber(m),count+64);sidx=sidx+1 end
stocks.stock[sidx]=item("minecraft:coal_block",0,1000)
hostEnv.files["usb_project_TEST.usb"]=planBytes
local S={seq=0,ids=ids,parks=parks,docks=ds,sources={stock={size=200}},ready={},reports={},jobs={},done={},leases={},active=false,confirmed=true,window=1,autoAlign=true,chatowner="tester",project="TEST",hash=P.hash,place=placement}
C.save("usb_host_state",S);C.save("usb_host_state",S)
local function boot()
 hostEnv.USB_TEST=true;host=assert(loadfile("usb_host.lua","t",hostEnv))("run")
end
boot()
local dirs={{0,-1},{1,0},{0,1},{-1,0}}
local function createWorker(id)
 local t={p=cp(parks[id]),dir=1,sel=1,inv={},energy=800,queue={},setup=true,last="",moves=0}
 turtles[id]=t;occupancy[key(t.p)]=id;local e=env(id);t.env=e
 local function below()return key(pos(t.p.x,t.p.y-1,t.p.z))end
 local function move(dx,dy,dz)
  local q=pos(t.p.x+dx,t.p.y+dy,t.p.z+dz)
  if world[key(q)]or occupancy[key(q)]then return false,"occupied"end
  if t.energy<=0 then return false,"out of fuel"end
  occupancy[key(t.p)]=nil;occupancy[key(q)]=id;t.p=q;t.energy=t.energy-1;t.moves=t.moves+1
  coroutine.yield("MOVE");return true
 end
 e.gps={locate=function()return t.p.x,t.p.y,t.p.z end}
 e.turtle={
  getFuelLevel=function()return t.energy end,getFuelLimit=function()return 100000 end,
  forward=function()return move(dirs[t.dir][1],0,dirs[t.dir][2])end,back=function()return move(-dirs[t.dir][1],0,-dirs[t.dir][2])end,
  up=function()return move(0,1,0)end,down=function()return move(0,-1,0)end,
  turnRight=function()t.dir=t.dir%4+1;return true end,
  select=function(i)t.sel=i end,getItemDetail=function(i)return cp(t.inv[i or t.sel])end,getItemCount=function(i)return t.inv[i or t.sel]and t.inv[i or t.sel].count or 0 end,
  getItemSpace=function(i)return 64-(t.inv[i or t.sel]and t.inv[i or t.sel].count or 0)end,
  refuel=function(n)local a=t.inv[t.sel];assert(a and a.name=="minecraft:coal_block"and n<=a.count);a.count=a.count-n;t.energy=t.energy+800*n;if a.count==0 then t.inv[t.sel]=nil end;return true end,
  suckDown=function(n)
   local d=assert(docks[below()],"Not above a dock");local dest=t.inv[t.sel]
   for i=1,108 do local a=stocks[d][i];if a and(not dest or match(a,dest))then
    local q=math.min(n,a.count,64-(dest and dest.count or 0));if q>0 then
     if not dest then dest=item(a.name,a.damage,0);t.inv[t.sel]=dest end
     dest.count=dest.count+q;a.count=a.count-q;if a.count==0 then stocks[d][i]=nil end
     coroutine.yield("PICKED");return true
    end
   end end;return false
  end,
  dropDown=function()
   local d=assert(docks[below()]);local a=t.inv[t.sel];if not a then return true end
   for i=1,108 do local b=stocks[d][i];if not b or match(a,b)and b.count<64 then
    if not b then b=item(a.name,a.damage,0);stocks[d][i]=b end
    local q=math.min(a.count,64-b.count);b.count=b.count+q;a.count=a.count-q
    if a.count==0 then t.inv[t.sel]=nil end;return true
   end end;return false
  end,
  inspectDown=function()local a=world[below()];if a then return true,{name=a.name,metadata=a.damage}end;return false end,
  digDown=function()
   local k=below();local a=world[k];if not a then return false end
   assert(not docks[k],"Dock must never be dug")
   world[k]=nil;dug=dug+1
   for i=1,16 do local old=t.inv[i];if not old or match(old,a)and old.count<64 then
    if old then old.count=old.count+1 else t.inv[i]=cp(a)end;break
   end end
   coroutine.yield("DUG");return true
  end,
  placeDown=function()
   local k=below();assert(not occupancy[k],"Worker collision")
   local a=t.inv[t.sel];assert(a,"No selected material")
   if expected[k].name=="minecraft:double_stone_slab"then
    assert(a.name=="minecraft:stone_slab" and a.damage==0)
    if world[k] then assert(world[k].name=="minecraft:stone_slab");world[k]=item("minecraft:double_stone_slab",0,1)
    else world[k]=item("minecraft:stone_slab",0,1)end
   else
    assert(not world[k] and match(a,expected[k]),"Wrong planned block "..k)
    world[k]=item(a.name,a.damage,1)
   end
   placed=placed+1;a.count=a.count-1;if a.count==0 then t.inv[t.sel]=nil end
   coroutine.yield("PLACED");return true
  end
 }
 assert(loadfile("usb_worker.lua","t",e))("setup",tostring(hostID))
 t.setup=false
 local function reboot()t.co=coroutine.create(function()assert(loadfile("usb_worker.lua","t",e))("auto")end)end
 t.reboot=reboot;reboot()
end
for _,id in ipairs(ids)do createWorker(id)end
host.start();assert(host.state().active)
local maxJobs=0;local maxDocks=0;local recallSent,recallParked,resumed=false,false,false;local diverted,redirectCrash=false,false;local selected,oldTarget;local pickupCrash,probeCrash=false,false
for tick=1,100000 do
 now=now+.2
 for _,id in ipairs(ids)do
  local t=turtles[id];local ok,why=coroutine.resume(t.co);assert(ok,tostring(why))
  if why=="DUG"and not digCrash then t.reboot();digCrash=true end
  if why=="MOVE"then
   local ws=t.env.dofile("usb_common.lua").load("usb_worker_state")
   local f=host.state().flight
   if not recallSent and f and f.id==id and ws.phase=="FIRST"and not ws.probe then
    selected=id;oldTarget=key(f.target);host.chat("tester","!build depot");recallSent=true
   end
   if recallSent and not recallParked and id==selected then
    assert(key(t.p)~=oldTarget,"Worker continued to the old build destination")
    if f and f.id==id and f.redirect and ws.travel and ws.travel.redirect and not redirectCrash then
     diverted=true;redirectCrash=true;t.reboot();boot();hostRestart=true
    end
   end
  end
  if why=="PLACED"and not crashed then t.reboot();crashed=true end
  if why=="PICKED"and not pickupCrash then t.reboot();pickupCrash=true end
  if why=="MOVE"and not probeCrash then local state=t.env.dofile("usb_common.lua").load("usb_worker_state");if state.probe then t.reboot();probeCrash=true end end
  if why=="MOVE"and not hostRestart and tick>20 then boot();hostRestart=true end
 end
 local jobs=0;for _ in pairs(host.state().jobs)do jobs=jobs+1 end;maxJobs=math.max(maxJobs,jobs);local nd=0;for _ in pairs(host.state().leases)do nd=nd+1 end;maxDocks=math.max(maxDocks,nd)
 if recallSent and not recallParked and not host.state().active and not host.state().drain then
  for _,id in ipairs(ids)do
   local t=turtles[id];assert(key(t.p)==key(parks[id]),"Not parked after recall")
   local ws=t.env.dofile("usb_common.lua").load("usb_worker_state")
   assert(not next(ws.openings or {}),"Recall left an open repair column")
  end
  assert(not host.state().flight and not next(host.state().depotFlights or {}),"Recall retained an airborne lease")
  assert(next(host.state().jobs),"Recall drained everything rather than saving unfinished work")
  recallParked=true
  host.start();assert(host.state().active or host.state().finished);resumed=true
 end
 if host.state().finished and not next(host.state().jobs)then
  for i=1,20 do now=now+.2;for _,id in ipairs(ids)do local ok,e=coroutine.resume(turtles[id].co);assert(ok,e)end end
  break
 end
 if tick==100000 then for id,t in pairs(turtles)do print(id,t.last,key(t.p),strict(t.env.dofile("usb_common.lua").load("usb_worker_state")))end;error("Timeout")end
end
assert(host.state().finished and crashed and hostRestart and recallSent and recallParked and resumed and diverted and redirectCrash)
for k,b in pairs(expected)do assert(match(world[k],b),"Incorrect final block "..k)end
assert(dug==2 and digCrash,"Expected exactly two planned openings and a restart")
assert(world[key(pos(2,4,0))].name=="minecraft:quartz_block","Correct isolated block changed")
assert(placed==5,"Wrong physical placement count (three restored quartz plus two slabs)")
for _,id in ipairs(ids)do assert(key(turtles[id].p)==key(parks[id])and not next(turtles[id].inv),"Worker not returned empty")end
assert(maxJobs>=math.min(2,#ids),"Parallel job assignment not exercised")
assert(maxDocks==#ds,"All dock leases not exercised")
assert(pickupCrash and probeCrash,"Missing restart injection")
print("PASS: immediate in-flight redirect and restart, real host/worker, "..#ids.." physical workers, "..#ds.." docks, "..placed.." exact blocks, "..transfers.." verified transfers, peak "..maxJobs.." assigned, host reboot mid-flight, worker reboot during probe/pickup/placement, all returned empty")
