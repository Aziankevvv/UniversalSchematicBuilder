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
local large=true
local count=tonumber(arg and arg[1])or 8
local dockCount=math.min(16,math.max(2,math.floor(count/4)))
local injectRecall=arg and (arg[2]=="recall"or arg[2]=="recallspread"or arg[2]=="recallrise"or arg[2]=="recallbuild"or arg[2]=="recallload")
local recallMode=arg and arg[2]
local planBytes=read("examples/Crystal-Pavilion.usb")
if large then
 -- 64 distinct X strips within a single five-chunk area; each has one block.
 ids={};parks={};ds={};world={};docks={};stocks={stock={}}
 for i=1,count do local id=42+i;ids[i]=id;parks[id]=pos(-6+math.floor((i-1)/dockCount),8,(i-1)%dockCount)end
 for i=1,dockCount do local d={name="dock"..i,pos=pos(-2,4,i-1)};ds[i]=d;stocks[d.name]={};local k=key(pos(d.pos.x,d.pos.y-1,d.pos.z));world[k]=item("chest",0,1);docks[k]=d.name end
 planBytes=("USB1\n%d 25 1 1 %d\nminecraft:stone 0 minecraft:stone 0 64\n"):format(count,count)..string.char(0,0,0,0,0,count,0,1)
 if recallMode=="recallbuild"then
  planBytes=("USB1\n%d 25 3 1 %d\nminecraft:stone 0 minecraft:stone 0 64\n"):format(count,count+2*(count-1))..string.char(0,0,0,0,0,count,0,1)..string.char(0,1,0,1,0,count-1,0,1)..string.char(0,1,0,2,0,count-1,0,1)
 end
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
local P=C.parse(planBytes);local placement={x=0,y=4,z=0,rot=large and 0 or 90,mirror=not large}
local plan=C.plan(P,placement)
for _,t in ipairs(plan)do for _,b in ipairs(t.points)do local k=key(b);assert(not expected[k]);local p=P.palette[b.k];expected[k]=item(p.block,p.blockmeta,1)end end
local sidx=1
for k,count in pairs(P.counts)do local n,m=k:match("^(.*)@(%d+)$");stocks.stock[sidx]=item(n,tonumber(m),count+64);sidx=sidx+1 end
stocks.stock[sidx]=item("minecraft:coal_block",0,1000)
hostEnv.files["usb_project_TEST.usb"]=planBytes
local S={seq=0,ids=ids,parks=parks,docks=ds,sources={stock={size=200}},ready={},reports={},jobs={},done={},leases={},active=false,confirmed=true,window=1,autoAlign=true,groupMode=true,chatowner="tester",project="TEST",hash=P.hash,place=placement}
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
  placeDown=function()
   local k=below();assert(not world[k]and not occupancy[k],"Duplicate placement or worker collision")
   local a=t.inv[t.sel];assert(match(a,expected[k]),"Wrong block "..k)
   world[k]=item(a.name,a.damage,1);placed=placed+1;a.count=a.count-1;if a.count==0 then t.inv[t.sel]=nil end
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
local maxJobs=0;local maxDocks=0;local maxLocal=0;local pickupCrash,probeCrash=false,false
local groupCrash,recallSent,recallResumed=false,false,false
local sawPartial,sawCleanup=false,false
local maxConvoyOut,maxConvoyBack,maxSpread=0,0,0;local lastStage=-1
local stageSeen={}

for tick=1,40000 do
 now=now+.2;local out,back=0,0
 for _,id in ipairs(ids)do
  local t=turtles[id];local ok,why=coroutine.resume(t.co);assert(ok,tostring(why))
  if why=="MOVE"then
   local ws=t.env.dofile("usb_common.lua").load("usb_worker_state")
   if ws.phase=="CONVOY_OUT"then
    out=out+1
    if ws.groupLeg==2 and not groupCrash and not injectRecall then t.reboot();boot();groupCrash=true end
    if ((recallMode=="recall"and ws.groupLeg==2)or(recallMode=="recallrise"and ws.groupLeg==1))and not recallSent then host.chat("tester","!build depot");recallSent=true end
   elseif ws.phase=="CONVOY_BACK"then back=back+1 end
   if recallMode=="recallspread"and ws.travel and ws.travel.route=="spread"and not recallSent then host.chat("tester","!build depot");recallSent=true end
  end
  if why=="PLACED"and not recallSent then assert(host.state().wave and host.state().wave.stage>=5,"Worker began building before group assembled")end
  if why=="PLACED"and not crashed then t.reboot();crashed=true end
  if why=="PICKED"and not pickupCrash then t.reboot();pickupCrash=true;if recallMode=="recallload"and not recallSent then host.chat("tester","!build depot");recallSent=true end end
  if why=="MOVE"and not probeCrash then local state=t.env.dofile("usb_common.lua").load("usb_worker_state");if state.probe then t.reboot();probeCrash=true end end
  if why=="MOVE"and not hostRestart and tick>20 then boot();hostRestart=true end
 end
 if recallMode=="recallbuild"and not recallSent then
  local partial,complete=false,false
  for _,id in ipairs(ids)do local st=turtles[id].env.dofile("usb_common.lua").load("usb_worker_state")
   if st.job then if st.cursor>0 and st.cursor<#st.job.points then partial=true elseif st.cursor==#st.job.points then complete=true end end
  end
  if partial and complete then host.chat("tester","!build depot");recallSent=true;sawPartial=true;sawCleanup=true end
 end
 maxConvoyOut=math.max(maxConvoyOut,out);maxConvoyBack=math.max(maxConvoyBack,back)
 local w=host.state().wave
 if w then local n=0;for _ in pairs(w.spread or {})do n=n+1 end;maxSpread=math.max(maxSpread,n)end
 if w and w.stage~=lastStage then
  print("stage",w.stage,"tick",tick);lastStage=w.stage;stageSeen[w.stage]=true
  if w.stage==1 then
   assert(w.outLevels and w.backLevels,"Tiered convoy missing")
   for id in pairs(w.members)do
    assert(w.loaded[id],"Member not loaded")
    assert(w.outLevels[id]>=w.level and w.outLevels[id]<=255)
    local axis=w.dx~=0 and "x"or"z";local sign=(axis=="x"and w.dx or w.dz)<0 and -1 or 1
    for other in pairs(w.members)do
     local diff=(parks[id][axis]-parks[other][axis])*sign
     if diff==0 then assert(w.outLevels[id]==w.outLevels[other],"Same row split")
     elseif diff>0 then assert(w.outLevels[id]<w.outLevels[other],"Leading row not lower")end
    end
   end
  end
  if w.stage==2 then for id in pairs(w.members)do
   assert(turtles[id].p.y==w.outLevels[id],"Worker did not rise to assigned tier")
  end end
  if w.stage==7 then for id in pairs(w.members)do
   assert(turtles[id].p.y==w.backLevels[id],"Worker did not gather at return tier")
  end end
  if w.stage==6 then assert(placed==P.total,"Returned before all tasks placed")end
 end
 if recallSent and not recallResumed and not host.state().active and not host.state().drain then
  for _,id in ipairs(ids)do assert(key(turtles[id].p)==key(parks[id]),"Not at park after group recall")end
  assert(host.start(),"Cannot resume saved group jobs");assert(host.state().wave and not host.state().wave.cancelled and host.state().wave.stage==0,"Recalled group not re-formed");recallResumed=true
 end
 local jobs=0;for _ in pairs(host.state().jobs)do jobs=jobs+1 end;maxJobs=math.max(maxJobs,jobs);local nd=0;for _ in pairs(host.state().leases)do nd=nd+1 end;maxDocks=math.max(maxDocks,nd)
 local nl=0;for _ in pairs(host.state().depotFlights or {})do nl=nl+1 end;maxLocal=math.max(maxLocal,nl)
 if host.state().finished and not next(host.state().jobs)then
  for i=1,20 do now=now+.2;for _,id in ipairs(ids)do local ok,e=coroutine.resume(turtles[id].co);assert(ok,e)end end
  break
 end
 if tick==40000 then for id,t in pairs(turtles)do print(id,t.last,key(t.p),strict(t.env.dofile("usb_common.lua").load("usb_worker_state")))end;error("Timeout")end
end
assert(host.state().finished and crashed and hostRestart)
for k,b in pairs(expected)do assert(match(world[k],b),"Incorrect final block "..k)end
assert(placed==P.total,"Wrong physical placed count")
for _,id in ipairs(ids)do assert(key(turtles[id].p)==key(parks[id])and not next(turtles[id].inv),"Worker not returned empty")end
assert(maxJobs>=math.min(2,#ids),"Parallel job assignment not exercised")
assert(maxDocks==#ds,"All dock leases not exercised")
assert(maxLocal>=1 and localMoves>0,"Parallel local flight not exercised")
assert(not next(host.state().depotFlights or {}),"Short flight lease left behind")
print("Peak concurrent local flights",maxLocal,"Local movement steps",localMoves,"Docks",maxDocks)
assert(pickupCrash and probeCrash,"Missing restart injection")
if injectRecall then assert(recallSent and recallResumed,"Group recall not exercised");assert(recallMode~="recallbuild"or sawPartial and sawCleanup,"Partial and completed workers not tested")
else assert(stageSeen[1]and stageSeen[4]and stageSeen[5]and stageSeen[6]and stageSeen[7]and stageSeen[10],"Missing group phase")
 assert(maxConvoyOut>1 and maxConvoyBack>1 and groupCrash,"Missing parallel convoy/restart")
end
print("Group physical movement concurrency outbound",maxConvoyOut,"return",maxConvoyBack,"parallel approach leases",maxSpread)
print("PASS: real host/worker, "..#ids.." physical workers, "..#ds.." docks, "..placed.." exact blocks, "..transfers.." verified transfers, peak "..maxJobs.." assigned, host reboot mid-flight, worker reboot during probe/pickup/placement, all returned empty")
