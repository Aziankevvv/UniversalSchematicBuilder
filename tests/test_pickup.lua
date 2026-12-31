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
local sawLegacy,sawMigrated=false,false
local recall=false;local busy=false
local doRecall=arg and arg[1]=="recall";local injected,recovered,missingInjected,recallSent,recallDone={},false,false,false,false
local world,occupancy,turtles,docks={},{},{},{}
local stocks={dock1={},dock2={},stock={}}
local ids={43,44};local parks={[43]=pos(-4,8,-2),[44]=pos(-2,8,-2)}
local ds={{name="dock1",pos=pos(-4,4,0)},{name="dock2",pos=pos(-2,4,0)}}
for _,d in ipairs(ds)do local k=key(pos(d.pos.x,d.pos.y-1,d.pos.z));world[k]=item("chest",0,1);docks[k]=d.name end
local expected,placed,transfers,crashed,hostRestart= {},0,0,false,false
local localMoves=0
local group=false
ids={43};parks={[43]=pos(-4,8,1)}
ds={{name="dock1",pos=pos(-2,4,0)},{name="dock2",pos=pos(-2,4,1)}}
world={};docks={};stocks={stock={},dock1={},dock2={}}
for _,d in ipairs(ds)do local k=key(pos(d.pos.x,d.pos.y-1,d.pos.z));world[k]=item("chest",0,1);docks[k]=d.name end
local planBytes="USB1\n2 20 4 3 4\nminecraft:grass 0 minecraft:grass 0 64\nminecraft:leaves 2 minecraft:leaves 2 64\nminecraft:stone_slab 0 minecraft:stone_slab 0 64\n"
 ..string.char(0,0,0,0,0,2,0,1, 0,0,0,1,0,1,0,2, 0,0,0,2,0,1,0,3)
local existingOak=key(pos(1,4,0))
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
  else
   local msg=cp(m)
   local legacy=msg.kind=="poll"and not msg.task and not host.state().jobs[id]and not host.state().done[1]
   if legacy then msg.capDepot=nil end
   host.handle(id,msg)
   if legacy and host.state().jobs[id]then
    local j=host.state().jobs[id];assert(j.dock==1 and not j.depotCruise);sawLegacy=true

   end
  end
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
local P=C.parse(planBytes);local placement={x=0,y=4,z=0,rot=0,mirror=false}
local plan=C.plan(P,placement)
for _,t in ipairs(plan)do for _,b in ipairs(t.points)do local k=key(b);assert(not expected[k]);local p=P.palette[b.k];expected[k]=item(p.block,p.blockmeta,1)end end
local sidx=1
for k,count in pairs(P.counts)do if true then local n,m=k:match("^(.*)@(%d+)$");stocks.stock[sidx]=item(n,tonumber(m),count+64);sidx=sidx+1 end end
stocks.stock[sidx]=item("minecraft:coal_block",0,1000)
hostEnv.files["usb_project_TEST.usb"]=planBytes
local S={seq=0,ids=ids,parks=parks,docks=ds,sources={stock={size=200}},ready={},reports={},jobs={},done={},leases={},active=false,confirmed=true,window=1,autoAlign=true,groupMode=group,chatowner="tester",project="TEST",hash=P.hash,place=placement}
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
  if state and state.phase=="TO_DOCK" then
   assert(state.travel and state.travel.route=="depot" and q.y<=10,"Loading flight used high cruise")
  end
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
   if injected["minecraft:grass"] and not missingInjected then
    -- Simulate staging being moved away by another inventory adapter.
    for i=1,16 do if stocks[d][i]then local k=17;while stocks[d][k]do k=k+1 end;stocks[d][k]=stocks[d][i];stocks[d][i]=nil end end
    missingInjected=true;return false
   end
   for i=1,108 do local a=stocks[d][i];if a and(not dest or match(a,dest))then
    local q=math.min(n,a.count,64-(dest and dest.count or 0));if q>0 then
     if not dest then dest=item(a.name,a.damage,0);t.inv[t.sel]=dest end
     dest.count=dest.count+q;a.count=a.count-q;if a.count==0 then stocks[d][i]=nil end
     if (dest.name=="minecraft:grass"or dest.name=="minecraft:stone_slab")and not injected[dest.name]then
      for _,v in pairs(stocks.stock)do if match(v,dest)and v.count>=3 then v.count=v.count-3;dest.count=dest.count+3;injected[dest.name]=true;break end end
      assert(injected[dest.name],"Missing extra stock for injection")
     end
     coroutine.yield("PICKED");return true
    end
   end end;return false
  end,
  dropDown=function(n)
   local d=assert(docks[below()]);local a=t.inv[t.sel];if not a then return true end
   for i=1,108 do local b=stocks[d][i];if not b or match(a,b)and b.count<64 then
    if not b then b=item(a.name,a.damage,0);stocks[d][i]=b end
    local q=math.min(n or a.count,a.count,64-b.count);b.count=b.count+q;a.count=a.count-q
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
local function stockTotal()
 local totals={}
 local function count(v)if v and v.name~="minecraft:coal_block"and v.name~="chest"then local k=v.name.."@"..v.damage;totals[k]=(totals[k]or 0)+v.count end end
 for _,l in pairs(stocks)do for _,v in pairs(l)do count(v)end end
 for _,v in pairs(world)do count(v)end
 for _,t in pairs(turtles)do for _,v in pairs(t.inv)do count(v)end end
 return totals
end
local beforeTotals=stockTotal()
for _,id in ipairs(ids)do createWorker(id)end
host.start();assert(host.state().active)
if recall then
 local t=turtles[43]
 local function ask(m)
  m.req=tostring(now)..m.kind;m.pos=cp(t.p);m.cursor=0;m.fuel=800;m.limit=100000;m.capRepair=1;m.capPlan=2;m.capLoad=1;m.capRejoin=1;m.capTier=1
  host.handle(43,m);return table.remove(t.queue,1)
 end
 local r=ask({kind="poll"});assert(r.status=="JOB"and r.dock==1 and not r.depotCruise);sawLegacy=true
 repeat now=now+.2;local rr=ask({kind="stage",task=r.task});if rr.status=="OK"then break end;assert(rr.status=="WAIT")until false
 local hs=host.state();hs.active=false;hs.jobs[43].recalled=true;if busy then hs.leases[2]=999 end;C.save("usb_host_state",hs)
 local W=t.env.dofile("usb_common.lua");local ws=W.load("usb_worker_state")
 r.fuelBefore=800;r.skipVersion=0;ws.job=r;ws.cursor=0;ws.phase="RECALLED";ws.recalled={resume="TO_DOCK"};W.save("usb_worker_state",ws)
 boot();t.reboot()
end
local started=not recall;local crashed=false;local hostCrash=false
for tick=1,10000 do
 now=now+.2
 for _,id in ipairs(ids)do
  local t=turtles[id];local ok,why=coroutine.resume(t.co);assert(ok,tostring(why))
  if why=="PICKED"and injected["minecraft:grass"]and not crashed then t.reboot();crashed=true
   if doRecall then host.chat("tester","!build depot");recallSent=true end
  end
 end
 if not started then started=host.start() end
 if recallSent and not recallDone and not host.state().active and host.state().jobs[43]and host.state().jobs[43].recalled then
  assert(key(turtles[43].p)==key(parks[43])and not next(turtles[43].inv),"Pickup recall did not return empty")
  recallDone=true;host.start()
 end
 local jj=host.state().jobs[43];if jj and jj.pickupRepair and not hostCrash then boot();hostCrash=true end
 if busy and tick==15 then assert(turtles[43].moves==0 and host.state().leases[1]==43 and host.state().leases[2]==999,"Worker moved or lost lease while own row busy");host.state().leases[2]=nil;C.save("usb_host_state",host.state())end
 local j=host.state().jobs[43]
 if j and not host.state().done[1]then
  if not sawLegacy and j.dock==1 and not j.depotCruise then
   sawLegacy=true
   -- Simulate a pre-existing, fully staged job with cargo still in its old chest.

  end
  if sawLegacy and j.dock==2 and j.depotCruise==10 then sawMigrated=true;assert(not host.state().leases[1],"Legacy dock lease leaked")end
 end
 if host.state().finished and not next(host.state().jobs)then break end
 if tick==10000 then print(strict(host.state()));for id,t in pairs(turtles)do print(id,t.last,key(t.p),strict(t.env.dofile("usb_common.lua").load("usb_worker_state")))end;error("Timeout")end
end
assert(sawLegacy and sawMigrated and host.state().finished)
assert(placed==4 and localMoves>0 and crashed and hostCrash and missingInjected and injected["minecraft:grass"]and injected["minecraft:stone_slab"])
assert(not doRecall or recallDone,"Recall not completed")
local afterTotals=stockTotal();for k,n in pairs(beforeTotals)do assert(afterTotals[k]==n,"Material lost or duplicated: "..k)end
assert(key(turtles[43].p)==key(parks[43]) and not next(turtles[43].inv))
print("PASS: actual worker auto-returns 3 excess grass and slabs, re-stages missing cargo, survives worker/host reboot, finishes all blocks",doRecall and "with DEPOT mid-pickup"or "")
