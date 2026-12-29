-- Universal Schematic Builder worker v0.1
local C=dofile("usb_common.lua")
assert(turtle,"Run on a Turtle")
local A={...};local base="usb_worker_state";local S=C.load(base)
local my=os.getComputerID()
local P
local function save()C.save(base,S)end
local req=0
local function rpc(kind,extra,host)
 req=req+1;local token=tostring(my)..":"..tostring(os.epoch and os.epoch("utc")or os.clock())..":"..req
 local m={kind=kind,req=token,pos=P,status=S and S.status or "SETUP",task=S and S.job and S.job.task,fuel=turtle.getFuelLevel(),limit=turtle.getFuelLimit(),cursor=S and S.cursor or 0}
 for k,v in pairs(extra or {})do m[k]=v end
 rednet.send(host or S.host,m,C.proto)
 local untilAt=os.clock()+4
 repeat
  local id,r=rednet.receive(C.proto,math.max(.05,untilAt-os.clock()))
  if id==(host or S.host)and type(r)=="table"and r.kind=="reply"and r.req==token then return r end
 until os.clock()>=untilAt
 return {status="WAIT",detail="Host not responding"}
end
local function inv()
 local t={}
 for i=1,16 do local it=turtle.getItemDetail(i);if it then local key=assert(C.key(it),"NBT cargo not supported");t[key]=(t[key]or 0)+it.count end end;return t
end
local function equal(a,b)
 for k,v in pairs(a)do if b[k]~=v then return false end end
 for k,v in pairs(b)do if a[k]~=v then return false end end
 return true
end
local function empty()return not next(inv())end
C.modem()
if A[1]=="setup"then
 assert(not S,"Already configured; preserve USB state")
 local host=assert(C.integer(A[2]),"Usage: usb_worker setup HOST_ID")
 assert(empty(),"Empty all cargo before registering")
 P=C.gps()
 local fuel=turtle.getFuelLevel();assert(fuel=="unlimited"or fuel>=20,"Refuel before setup")
 local r=rpc("register",nil,host);assert(r.status=="OK",r.detail or "Host not ready")
 S={seq=0,host=host,park=r.park,phase="IDLE",cursor=0,status="READY",token=0};save();save()
 os.setComputerLabel("USB-"..my);print("Registered. Run usb_worker auto.");return
end
assert(S,"Run usb_worker setup HOST_ID first")
if A[1]=="status"then print("Host "..S.host.." | "..S.phase.." | "..S.status);print("Park "..C.pos(S.park));return end
assert(A[1]=="auto"or not A[1],"Usage: usb_worker setup HOST_ID | auto | status")
local function set(s)
 S.status=s;term.clear();term.setCursorPos(1,1);print("UNIVERSAL BUILDER "..my);print(s)
 if S.job then print("Task "..S.job.task.."  "..S.cursor.."/"..#S.job.points)end
end
local function gpscheck()
 P=C.gps();return P
end
local function waitRpc(k,extra)
 while true do
  local r=rpc(k,extra)
  if r.status=="OK"or r.status=="GO"or r.status=="FINISHED"then return r end
  if r.status=="ERROR"then set("BLOCKED: "..tostring(r.detail));sleep(2)
  else set((r.status=="PAUSE"and "PAUSED by host"or tostring(r.detail or r.status)));sleep(1)end
 end
end
local lastControl=-10
local function control(force)
 if force or os.clock()-lastControl>=2 then
  while true do
   local r=rpc("poll")
   if r.status=="GO"then lastControl=os.clock();return end
   assert(r.status~="FINISHED","Host finished a still-moving job")
   set(r.status=="PAUSE"and "PAUSED by host"or(r.detail or r.status));sleep(1)
  end
 end
end
local function motion(fn,label)
 while true do
  control()
  local ok,why=fn()
  if ok then return end
  set("BLOCKED "..label..": "..tostring(why));sleep(2);gpscheck()
 end
end
local function vertical(y)
 while P.y<y do motion(turtle.up,"up");P.y=P.y+1 end
 while P.y>y do motion(turtle.down,"down");P.y=P.y-1 end
end
-- Heading is never guessed after power loss; the probe is durable. It is
-- performed only at the exclusive cruise level, never inside another strip.
local dirs={{x=0,z=-1},{x=1,z=0},{x=0,z=1},{x=-1,z=0}}
local heading
local function undoProbe()
 if not S.probe then return end
 gpscheck();local o=S.probe
 if not C.eq(P,o)then
  assert(P.y==o.y and math.abs(P.x-o.x)+math.abs(P.z-o.z)==1,"GPS probe too far from journal")
  motion(turtle.back,"GPS probe reverse");gpscheck();assert(C.eq(P,o),"Probe origin mismatch")
 end
 S.probe=nil;save()
end
local function calibrate()
 undoProbe();gpscheck()
 for _=1,4 do
  control();local o=C.xyz(P.x,P.y,P.z);S.probe=o;save()
  if turtle.forward()then
   local ok,q=pcall(C.gps)
   if ok then
    for i,d in ipairs(dirs)do if q.y==o.y and q.x-o.x==d.x and q.z-o.z==d.z then heading=i;break end end
   end
   -- Undo physical forward before surfacing a missing/uncertain GPS fix.
   motion(turtle.back,"GPS calibration back");gpscheck();assert(C.eq(P,o),"Calibration did not return to exact origin")
   S.probe=nil;save()
   assert(ok and heading,"GPS heading uncertain")
   return
  else S.probe=nil;save();motion(turtle.turnRight,"turn for calibration")end
 end
 error("No clear GPS calibration step in reserved flight lane")
end
local function face(want)
 assert(heading)
 while heading~=want do motion(turtle.turnRight,"turn");heading=heading%4+1 end
end
local function horiz(x,z)
 while P.x~=x do local d=P.x<x and 2 or 4;face(d);motion(turtle.forward,"X");P.x=P.x+dirs[d].x end
 while P.z~=z do local d=P.z<z and 3 or 1;face(d);motion(turtle.forward,"Z");P.z=P.z+dirs[d].z end
end
local function travel(target)
 if not S.travel and C.eq(P,target)then return end
 if not S.travel then
  S.token=S.token+1;S.travel={target=target,nonce=S.token};save()
 else assert(C.eq(S.travel.target,target),"Interrupted flight destination differs")end
 local nonce=S.travel.nonce
 -- If a previous completion acknowledgement was lost, retry completion
 -- before requesting a fresh flight. Host will acknowledge the same nonce.
 gpscheck()
 if C.eq(P,target)and S.travel.arrived then waitRpc("flight_done",{nonce=nonce});S.travel=nil;save();return end
 waitRpc("flight",{nonce=nonce,target=target})
 set("FLYING to "..C.pos(target))
 undoProbe();gpscheck()
 vertical(S.job.cruise);if not heading then calibrate()end;horiz(target.x,target.z);vertical(target.y)
 gpscheck();assert(C.eq(P,target),"Flight GPS mismatch");S.travel.arrived=true;save()
 waitRpc("flight_done",{nonce=nonce});S.travel=nil;save()
end
local function pickupExpected(j)
 local need={};for _,w in ipairs(j.slots)do need[w.key]=(need[w.key]or 0)+w.count end
 while true do
  local got=inv();for k,n in pairs(got)do assert(need[k]and n<=need[k],"Unexpected pickup item "..k)end
  if equal(got,need)then return end
  control();local slot
  -- Pick only into an empty or matching, non-full slot; the chest's exact
  -- staged manifest is validated by host. If stack boundaries get merged,
  -- actual inventory totals (not call count) remain authoritative.
  for i=1,16 do if turtle.getItemCount(i)==0 then slot=i;break end end
  if not slot then
   for i=1,16 do local it=turtle.getItemDetail(i);local k=C.key(it);if k and (need[k]or 0)>(got[k]or 0)and turtle.getItemSpace(i)>0 then slot=i;break end end
  end
  assert(slot,"Inventory full before manifest complete")
  turtle.select(slot)
  -- Suck no more than the remaining total. If the next item fills a slot,
  -- its exact name and quantity are checked immediately before doing more.
  local remaining=0;for k,n in pairs(need)do remaining=remaining+math.max(0,n-(got[k]or 0))end
  local ok=turtle.suckDown(math.min(64,remaining,turtle.getItemSpace(slot)))
  if not ok then set("Waiting for exact staged cargo");sleep(1)end
 end
end
local function refuel(j)
 local required=j.amounts[C.FUEL]or 0
 while (inv()[C.FUEL]or 0)>required do
  control();local used=false
  for i=1,16 do if C.key(turtle.getItemDetail(i))==C.FUEL then
   turtle.select(i)
   local count=math.min(turtle.getItemCount(i),(inv()[C.FUEL]or 0)-required)
   assert(turtle.refuel(count),"Coal block fuel refused");used=true;break
  end end
  assert(used,"Missing fuel")
 end
 assert(equal(inv(),j.amounts),"Loaded material mismatch after refuel")
 local level=turtle.getFuelLevel()
 local spent=math.max(0,j.fuelBefore-(j.fuelAtDock or j.fuelBefore));assert(level=="unlimited"or level>=j.budget-spent,"Insufficient remaining fuel")
end
local function verifyBlock(p)
 local ok,b=turtle.inspectDown();if not ok then return false end
 assert(b.name==p.block and tonumber(b.metadata or b.damage or 0)==p.blockmeta,"Unexpected block below: "..tostring(b.name).." (never dig)")
 return true
end
local function put(b,p)
 if verifyBlock(p)then return end
 local slot
 for i=1,16 do if C.key(turtle.getItemDetail(i))==p.key then slot=i;break end end
 assert(slot,"Missing loaded block "..p.key)
 control();turtle.select(slot);local ok,e=turtle.placeDown()
 if not ok then assert(verifyBlock(p),"Placement blocked: "..tostring(e))else assert(verifyBlock(p),"Placed block state mismatch")end
end
local function dump()
 for i=1,16 do turtle.select(i);while turtle.getItemCount(i)>0 do control();local before=turtle.getItemCount(i);turtle.dropDown()
  if turtle.getItemCount(i)>=before then set("Return chest full");sleep(2)end
 end end
end
local function swapFile(path,bytes,hash)
 assert(C.hash(bytes)==hash and load(bytes,"@"..path),"Update checksum / syntax mismatch")
 C.writeBytes(path..".new",bytes)
 if fs.exists(path..".bak")then error("Update backup exists; inspect first")end
 fs.move(path,path..".bak")
 local ok,e=pcall(fs.move,path..".new",path)
 if not ok then fs.move(path..".bak",path);error(e)end
 assert(C.bytes(path)==bytes,"Update verification failed")
end
local function update(r)
 assert(not S.job and C.eq(P,S.park),"Cannot update a moving worker")
 if not(fs.exists("startup.lua")and fs.exists("usb_startup.lua")and C.bytes("startup.lua")==C.bytes("usb_startup.lua"))then
  rpc("updated",{status="ERROR: USB startup not active"});return
 end
 local w,c=C.fetch(C.URL.."usb_worker.lua"),C.fetch(C.URL.."usb_common.lua")
 assert(C.hash(w)==r.workerHash and C.hash(c)==r.commonHash,"Release changed during update")
 assert(load(w)and load(c),"Invalid Lua update")
 if C.bytes("usb_worker.lua")==w and C.bytes("usb_common.lua")==c then rpc("updated",{status="ALREADY"});return end
 -- Stage both checked files before replacing either. Startup can recover
 -- both .bak files if a reboot interrupts the two-file commit.
 C.writeBytes("usb_worker.lua.new",w);C.writeBytes("usb_common.lua.new",c)
 C.writeBytes("usb_update_pending","1")
 swapFile("usb_common.lua",c,r.commonHash);swapFile("usb_worker.lua",w,r.workerHash)
 fs.delete("usb_update_pending")
 fs.delete("usb_worker.lua.bak");fs.delete("usb_common.lua.bak")
 rpc("updated",{status="INSTALLED"});os.reboot()
end
local function runJob()
 local j=S.job
 if S.phase=="STAGE"then
  waitRpc("stage");S.phase="TO_DOCK";save()
 end
 if S.phase=="TO_DOCK"then
  travel(j.dockPos);j.fuelAtDock=turtle.getFuelLevel()=="unlimited"and j.fuelBefore or turtle.getFuelLevel();S.phase="PICKUP";save()
 end
 if S.phase=="PICKUP"then
  gpscheck();assert(C.eq(P,j.dockPos),"Interrupted pickup not at dock");pickupExpected(j)
  waitRpc("loaded");S.phase="REFUEL";save()
 end
 if S.phase=="REFUEL"then
  refuel(j);S.phase="FIRST";save()
 end
 if S.phase=="FIRST"then
  local b=j.points[1];travel(C.xyz(b.x,j.cruise-1,b.z))
  waitRpc("departed");S.phase="BUILD";save()
 end
 if S.phase=="BUILD"then
  while S.cursor<#j.points do
   local b=j.points[S.cursor+1];local p=j.palette[b.k]
   gpscheck()
   if S.travel or P.x~=b.x or P.z~=b.z then
    -- All points in this batch share the same exclusive X row inside one
    -- chunk. Local reposition stays in that strip, one level below the
    -- shared cruise plane, so other rows can work concurrently.
    if not S.travel and heading and P.x==b.x and math.floor(P.z/16)==math.floor(b.z/16)then
     vertical(j.cruise-1);horiz(b.x,b.z);gpscheck()
     assert(P.x==b.x and P.z==b.z and P.y==j.cruise-1,"Local GPS mismatch")
    else travel(C.xyz(b.x,j.cruise-1,b.z))end
   end
   set("BUILDING");vertical(b.y+1);gpscheck()
   assert(P.x==b.x and P.z==b.z and P.y==b.y+1,"Placement GPS mismatch")
   put(b,p);S.cursor=S.cursor+1;save()
  end
  S.phase="RETURN_REQUEST";save()
 end
 if S.phase=="RETURN_REQUEST"then
  local r=waitRpc("return");j.returnPos=r.dockPos;S.phase="RETURN_DOCK";save()
 end
 if S.phase=="RETURN_DOCK"then
  travel(j.returnPos);S.phase="DUMP";save()
 end
 if S.phase=="DUMP"then
  gpscheck();assert(C.eq(P,j.returnPos),"Not at return dock");dump();assert(empty(),"Cargo remains");S.phase="PARK";save()
 end
 if S.phase=="PARK"then travel(S.park);S.phase="FINISH";save()end
 if S.phase=="FINISH"then
  gpscheck();waitRpc("finish");S.job=nil;S.cursor=0;S.phase="IDLE";S.status="READY";save()
 end
end
while true do
 local ok,e=pcall(function()
  gpscheck()
  if S.job then
   if S.phase~="FINISH"then control(true)end;runJob()
  else
   assert(C.eq(P,S.park),"Idle Turtle not at assigned park")
   assert(empty(),"Idle Turtle inventory must be empty")
   set("READY")
   local r=rpc("poll")
   if r.status=="JOB"then
    r.fuelBefore=turtle.getFuelLevel()=="unlimited"and r.budget or turtle.getFuelLevel()
    S.job=r;S.cursor=0;S.phase="STAGE";save()
   elseif r.status=="UPDATE"then update(r)
   else set(r.detail or r.status);sleep(1)end
  end
 end)
 if not ok then
  if tostring(e):find("Terminated",1,true)then error(e,0)end
  set("BLOCKED: "..tostring(e));sleep(2)
 end
end
