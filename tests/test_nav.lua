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
local ids={43,44};local parks={[43]=pos(-4,8,-2),[44]=pos(-2,8,-2)}
local ds={{name="dock1",pos=pos(-4,4,0)},{name="dock2",pos=pos(-2,4,0)}}
for _,d in ipairs(ds)do local k=key(pos(d.pos.x,d.pos.y-1,d.pos.z));world[k]=item("chest",0,1);docks[k]=d.name end
local expected,placed,transfers,crashed,hostRestart= {},0,0,false,false
local localMoves=0
local mode=arg and arg[1]or"new"
local scenario=arg and arg[2]or"flat"
local oldWorker
if mode=="old"then
 local f=io.open("before/usb_worker.lua","rb")
 if not f then f=assert(io.popen("git show 85059a74d2bf647f30f53b6ea13a437e92ff4d0d:usb_worker.lua","r"))end
 oldWorker=f:read("*a");f:close();assert(#oldWorker==25902,"Unexpected comparison worker")
end
local function workerChunk(e)
 if oldWorker then return assert(load(oldWorker,"@previous_usb_worker.lua","t",e))end
 return assert(loadfile("usb_worker.lua","t",e))
end
ids={43};parks={[43]=pos(-4,8,0)};ds={{name="dock1",pos=pos(-2,4,0)}}
world={};docks={};stocks={stock={},dock1={}}
world[key(pos(-2,3,0))]=item("chest",0,1);docks[key(pos(-2,3,0))]="dock1"
local blocks={}
local function run(x,y,z,k)
 blocks[#blocks+1]=string.char(math.floor(x/256),x%256,math.floor(z/256),z%256,y,1,0,k or 1)
end
for z=0,15 do if scenario~="obstacle"or z~=7 then run(0,0,z)end end
if scenario=="repair-recall"or scenario=="side"then run(0,1,0)end
run(1,184,0)
local planBytes=("USB1\n2 185 16 1 %d\nminecraft:stone 0 minecraft:stone 0 64\n"):format(#blocks)..table.concat(blocks)
local protected={}
local function obstacle(x,y,z)
 local p=key(pos(x,y,z));world[p]=item("minecraft:stone",0,1);protected[p]=world[p]
end
if scenario=="obstacle"then
 -- A real obstacle between two target columns, and a roof above the last.
 for y=5,7 do obstacle(0,y,7)end
 obstacle(0,6,6);obstacle(0,6,15)
end
if scenario=="repair-recall"or scenario=="side"then world[key(pos(0,5,0))]=item("minecraft:stone",0,1)end
if scenario=="side"then world[key(pos(0,4,0))]=item("minecraft:stone",0,1)end
local highSteps,localSteps=0,0
local dug=0
local buildMoves=0;local maxLocalY=0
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
 e.rednet={open=function()end,broadcast=function(m,proto)
  if id==hostID then for _,t in pairs(turtles)do t.controlQueue=t.controlQueue or {};t.controlQueue[#t.controlQueue+1]=cp(m)end end
 end,send=function(to,m,proto)
  strict(m)
  if id==hostID then
   local t=turtles[to];local reply=cp(m)
   -- Deliberately deliver one stale successful poll after the newer DEPOT
   -- broadcast. The epoch must not let it clear the immediate recall.
   if scenario=="async-recall"and host.state().drain and m.status=="GO"and not t.staleSent then
    reply.controlEpoch=(m.controlEpoch or 0)-1;reply.recall=false;t.staleSent=true
   end
   t.queue[#t.queue+1]=reply
  else host.handle(id,cp(m))end
 end,receive=function()
  local t=turtles[id]
  if t.listener and coroutine.running()==t.listener then
   t.controlQueue=t.controlQueue or {}
   if #t.controlQueue==0 then coroutine.yield("LISTEN")end
   if #t.controlQueue>0 then return hostID,table.remove(t.controlQueue,1)end
   return nil
  end
  if #t.queue>0 then return hostID,table.remove(t.queue,1)end
  if t.setup then return nil end
  coroutine.yield("RECV")
  if #t.queue>0 then return hostID,table.remove(t.queue,1)end
 end}
 if id~=hostID and scenario=="async-recall"then
  e.parallel={waitForAny=function(work,listener)
   local main=coroutine.create(work);local t=turtles[id];t.listener=coroutine.create(listener)
   while coroutine.status(main)~="dead"do
    local ok,err=coroutine.resume(t.listener);assert(ok,err)
    local yes,event=coroutine.resume(main);assert(yes,event)
    if coroutine.status(main)~="dead"then coroutine.yield(event)end
   end
  end}
 end
 return e
end
hostEnv=env(hostID)
local C=hostEnv.dofile("usb_common.lua")
local P=C.parse(planBytes);local placement={x=0,y=4,z=0,rot=0,mirror=false,repair=scenario=="repair-recall"or scenario=="side"}
local plan=C.plan(P,placement)
for _,t in ipairs(plan)do for _,b in ipairs(t.points)do local k=key(b);assert(not expected[k]);local p=P.palette[b.k];expected[k]=item(p.block,p.blockmeta,1)end end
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
  local state=t.env.dofile("usb_common.lua").load("usb_worker_state")
  if state and state.travel and state.travel.route=="depot"then
   assert(q.y<=10,"Depot flight climbed above Y10")
   assert(q.x<0,"Depot flight crossed build")
   localMoves=(localMoves or 0)+1
  end
  if world[key(q)]or occupancy[key(q)]then return false,"occupied"end
  if state and state.phase=="BUILD"and state.job and state.job.task==1 then
   buildMoves=buildMoves+1;maxLocalY=math.max(maxLocalY,q.y)
   if q.y>20 then highSteps=highSteps+1 end
  end
  if t.energy<=0 then return false,"out of fuel"end
  occupancy[key(t.p)]=nil;occupancy[key(q)]=id;t.p=q;t.energy=t.energy-1;t.moves=t.moves+1
  coroutine.yield("MOVE");return true
 end
 e.gps={locate=function()return t.p.x,t.p.y,t.p.z end}
 e.turtle={
  getFuelLevel=function()return t.energy end,getFuelLimit=function()return 100000 end,
  forward=function()return move(dirs[t.dir][1],0,dirs[t.dir][2])end,back=function()return move(-dirs[t.dir][1],0,-dirs[t.dir][2])end,
  up=function()return move(0,1,0)end,down=function()return move(0,-1,0)end,
  turnRight=function()t.dir=t.dir%4+1;return true end,turnLeft=function()t.dir=(t.dir+2)%4+1;return true end,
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
  inspectUp=function()local a=world[key(pos(t.p.x,t.p.y+1,t.p.z))];if a then return true,{name=a.name,metadata=a.damage}end;return false end,
  inspect=function()local d=dirs[t.dir];local a=world[key(pos(t.p.x+d[1],t.p.y,t.p.z+d[2]))];if a then return true,{name=a.name,metadata=a.damage}end;return false end,
  digDown=function()
   local k=below();local a=world[k];if not a then return false end
   assert(not protected[k]and not docks[k],"Protected block dug")
   world[k]=nil;dug=dug+1
   for i=1,16 do local old=t.inv[i];if not old or match(old,a)and old.count<64 then
    if old then old.count=old.count+1 else t.inv[i]=cp(a)end;break
   end end
   coroutine.yield("DUG");return true
  end,
  placeDown=function()
   local k=below();assert(not world[k]and not occupancy[k],"Duplicate placement or worker collision")
   local a=t.inv[t.sel];assert(match(a,expected[k]),"Wrong block "..k)
   world[k]=item(a.name,a.damage,1);placed=placed+1;a.count=a.count-1;if a.count==0 then t.inv[t.sel]=nil end
   coroutine.yield("PLACED");return true
  end
 }
 workerChunk(e)("setup",tostring(hostID))
 t.setup=false
 local function reboot()t.co=coroutine.create(function()workerChunk(e)("auto")end)end
 t.reboot=reboot;reboot()
end
for _,id in ipairs(ids)do createWorker(id)end
host.start();assert(host.state().active)
local midRestart,probeRestart,recallSent,recallResumed,stoppedCount=false,false,false,false,nil
for tick=1,30000 do
 now=now+.2
 for _,id in ipairs(ids)do
  local t=turtles[id];local ok,why=coroutine.resume(t.co);assert(ok,tostring(why))
  if why=="MOVE"and mode=="new"and scenario=="restart"then
   local ws=t.env.dofile("usb_common.lua").load("usb_worker_state")
   if ws.phase=="BUILD"and ws.job.task==1 and ws.cursor>0 and not midRestart then t.reboot();boot();midRestart=true
   elseif ws.localProbe and ws.probe and not probeRestart then t.reboot();boot();probeRestart=true end
  end
  if mode=="new"and not recallSent and ((why=="PLACED"and (scenario=="recall"or scenario=="async-recall")and placed>=3)or(why=="DUG"and scenario=="repair-recall"))then
   host.chat("tester","!build depot");recallSent=true;stoppedCount=placed
  end
 end
 if recallSent and not recallResumed and not host.state().active and not host.state().drain then
  assert(key(turtles[43].p)==key(parks[43]),"Worker did not park")
  assert(placed-stoppedCount<=1,"Kept building after DEPOT")
  if scenario=="repair-recall"then
   assert(world[key(pos(0,5,0))]and not world[key(pos(0,4,0))],"Repair roof not closed immediately, or unrelated block built")
   local ws=turtles[43].env.dofile("usb_common.lua").load("usb_worker_state");assert(not next(ws.openings or {}),"Open repair journal remained after recall")
  end
  assert(next(host.state().jobs),"Unfinished task lost on recall")
  host.start();recallResumed=true
 end
 if host.state().finished and not next(host.state().jobs)then
  for i=1,10 do now=now+.2;for _,id in ipairs(ids)do local ok,e=coroutine.resume(turtles[id].co);assert(ok,e)end end
  break
 end
 if tick==30000 then for id,t in pairs(turtles)do print(id,t.last,key(t.p),strict(t.env.dofile("usb_common.lua").load("usb_worker_state")))end;print(strict(host.state()));error("Timeout")end
end
assert(host.state().finished)
for k,b in pairs(expected)do assert(match(world[k],b),"Incorrect final block "..k)end
for k,b in pairs(protected)do assert(match(world[k],b),"Protected obstruction changed "..k)end
assert(placed==P.total-(scenario=="side"and 2 or 0)+(scenario=="repair-recall"and 1 or 0),"Wrong physical placed count "..placed)
if scenario=="side"then assert(dug==0,"Correct existing roof was dug unnecessarily")end
assert(key(turtles[43].p)==key(parks[43])and not next(turtles[43].inv),"Worker not returned empty")
assert(not next(host.state().localProbes or {}),"GPS probe lease leaked")
if scenario=="restart"and mode=="new"then assert(midRestart and probeRestart,"Local restart recovery not exercised")end
if (scenario=="recall"or scenario=="repair-recall"or scenario=="async-recall")and mode=="new"then assert(recallSent and recallResumed,"DEPOT not exercised")end
if scenario=="async-recall"then assert(turtles[43].staleSent,"Stale reply not exercised")end
print("PASS",mode,scenario,"build moves",buildMoves,"high moves",highSteps,"all moves",turtles[43].moves,"placed",placed)
