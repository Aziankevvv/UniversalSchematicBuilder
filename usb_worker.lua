-- Universal Schematic Builder worker v0.3 | Short depot routes
local C=dofile("usb_common.lua")
assert(turtle,"Run on a Turtle")
local A={...};local base="usb_worker_state";local S=C.load(base)
local my=os.getComputerID()
local P
local function save()C.save(base,S)end
local req=0;local recallRequested=false;local redirectSupported=false;local navRedirectSupported=false;local groupCancelled=false;local groupHold=false
local controlEpoch=-1
local ignoredItems=S and S.skipItems or {}
local ignoredVersion=S and S.skipVersion or -1
local skipSupported=false
local function acceptSkips(r)
 local v=tonumber(r.skipVersion);skipSupported=v~=nil
 if v and v>=ignoredVersion then
  ignoredItems=type(r.skipItems)=="table"and r.skipItems or {}
  if v~=ignoredVersion then ignoredVersion=v
   if S then S.skipItems=ignoredItems;S.skipVersion=ignoredVersion;save()end
  end
 end
end
local function ignored(k)return skipSupported and ignoredItems[k]==true end
local asyncControl=parallel and type(parallel.waitForAny)=="function"
local function acceptControl(r)
 local epoch=tonumber(r.controlEpoch)
 if epoch then
  if epoch<controlEpoch then return end
  controlEpoch=epoch
 elseif controlEpoch>=0 then return end
 recallRequested=r.recall==true;redirectSupported=r.capRedirect==1;navRedirectSupported=r.capNav==1
 groupCancelled=r.groupCancelled==true;groupHold=r.groupHold==true
end

local function rpc(kind,extra,host)
 req=req+1;local token=tostring(my)..":"..tostring(os.epoch and os.epoch("utc")or os.clock())..":"..req
 local m={kind=kind,req=token,pos=P,capRepair=1,capPlan=2,capDepot=1,capRecall=1,capRedirect=1,capVoid=1,capGroup=1,capNav=1,capSkip=1,capRoute=1,capLoad=1,capRejoin=1,capTier=1,status=S and S.status or "SETUP",task=S and S.job and S.job.task,fuel=turtle.getFuelLevel(),limit=turtle.getFuelLimit(),cursor=S and S.cursor or 0}
 for k,v in pairs(extra or {})do m[k]=v end
 rednet.send(host or S.host,m,C.proto)
 local untilAt=os.clock()+4
 repeat
  local id,r=rednet.receive(C.proto,math.max(.05,untilAt-os.clock()))
  if id==(host or S.host)and type(r)=="table"and r.kind=="reply"and r.req==token then acceptControl(r);acceptSkips(r);return r end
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
-- A persisted diversion is committed before the next physical movement.
-- Local depot hops are already short: keep their row leases until arrival.
-- A heading probe or open repair column must be restored before diverting.
local function divertFlight()
 if not redirectSupported or not recallRequested or S.probe or S.groupProbe or S.localProbe or next(S.openings or {})then return end
 if S.phase=="CONVOY_OUT"or S.phase=="CONVOY_BACK"then
  -- Cancel the formation at a movement boundary. Preserve cargo and cursor;
  -- regular reserved return paths take priority over the cancelled wave.
  S.recalled={resume=S.phase=="CONVOY_OUT"and "FIRST"or"RETURN_REQUEST",directColumn=(S.groupLeg==1 or S.groupLeg==9)and P.x==S.park.x and P.z==S.park.z};S.phase="RECALL";S.groupLeg=nil;save();error("USB_RECALL_DIVERT",0)
 end
 if not S.travel then
  if S.phase=="BUILD"then S.recalled={resume="BUILD"};S.phase="RECALL";save();error("USB_RECALL_DIVERT",0)end
  return
 end
 if S.travel.route=="depot"or(S.travel.route=="spread"and not navRedirectSupported)or S.travel.redirect or S.travel.arrived then return end
 if S.phase~="TO_DOCK"and S.phase~="FIRST"and S.phase~="BUILD"and S.phase~="RETURN_DOCK"and S.phase~="GATHER_BACK"then return end
 S.recalled={resume=S.phase=="GATHER_BACK"and"RETURN_REQUEST"or S.phase};S.phase="RECALL";S.travel.route=nil;S.travel.level=nil;S.travel.redirect=true;S.travel.target=S.park;save()
 error("USB_RECALL_DIVERT",0)
end
local function waitRpc(k,extra)
 while true do
  local r=rpc(k,extra)
   if k=="flight"then if r.status=="RECALL"and S.travel and S.travel.route=="spread"then return r end;divertFlight()end
   if recallRequested and k:match("^group_")and k~="group_assembled"and k~="group_probe"and k~="group_probe_done"then return {status="RECALL"}end
   if recallRequested and ((k=="stage"and C.eq(P,S.park))or k=="pickup_reconcile"or(k=="return"and r.status~="OK"))then return {status="RECALL"}end
  if r.status=="OK"or r.status=="GO"or r.status=="FINISHED"then return r end
  if r.status=="ERROR"then set("BLOCKED: "..tostring(r.detail));sleep(2)
  else set((r.status=="PAUSE"and "PAUSED by host"or tostring(r.detail or r.status)));sleep(1)end
 end
end
local lastControl=-10
local function control(force)
 if force or os.clock()-lastControl>=(S.phase=="BUILD"and 1 or 2)then
  while true do
   local r=rpc("poll")
   if r.status=="GO"then
    if groupHold and (S.phase=="CONVOY_OUT"or S.phase=="CONVOY_BACK")and not S.groupProbe then
     repeat set("GROUP HOLD / GPS");rpc("group_hold");if groupHold and not recallRequested then sleep(1)end until not groupHold or recallRequested
    end
    lastControl=os.clock();return
   end
   assert(r.status~="FINISHED","Host finished a still-moving job")
   set(r.status=="PAUSE"and "PAUSED by host"or(r.detail or r.status));sleep(1)
  end
 end
end
local function motion(fn,label)
 while true do
  control();divertFlight()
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
  control();divertFlight();local o=C.xyz(P.x,P.y,P.z);S.probe=o;save()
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
 while heading~=want do
  if turtle.turnLeft and (heading-want)%4==1 then motion(turtle.turnLeft,"turn");heading=(heading+2)%4+1
  else motion(turtle.turnRight,"turn");heading=heading%4+1 end
 end
end
local function horiz(x,z)
 while P.x~=x do local d=P.x<x and 2 or 4;face(d);motion(turtle.forward,"X");P.x=P.x+dirs[d].x end
 while P.z~=z do local d=P.z<z and 3 or 1;face(d);motion(turtle.forward,"Z");P.z=P.z+dirs[d].z end
end
local function travel(target,depotLevel,spread)
 if not S.travel and C.eq(P,target)then return end
 if not S.travel then
  S.token=S.token+1;S.travel={target=target,nonce=S.token,route=depotLevel and "depot"or spread and "spread"or nil,level=depotLevel};save()
 else assert(C.eq(S.travel.target,target),"Interrupted flight destination differs")end
 local nonce=S.travel.nonce
 -- If a previous completion acknowledgement was lost, retry completion
 -- before requesting a fresh flight. Host will acknowledge the same nonce.
 gpscheck()
 if C.eq(P,target)and S.travel.arrived then waitRpc("flight_done",{nonce=nonce,route=S.travel.route});S.travel=nil;save();return end
 local r=waitRpc(S.travel.redirect and "flight_redirect"or"flight",{nonce=nonce,target=target,route=S.travel.route})
 if r.status=="RECALL"and S.travel.route=="spread"then S.travel.route=nil;save();divertFlight();error("Unacknowledged group recall")end
 if S.travel.route=="spread"and r.flightLevel then
  assert(C.integer(r.flightLevel)and r.flightLevel>=S.job.cruise and r.flightLevel<=255,"Invalid group approach altitude")
  assert(not S.travel.level or S.travel.level==r.flightLevel,"Group approach altitude changed")
  S.travel.level=r.flightLevel;save()
 end
 set((S.travel.redirect and"DEPOT RECALL to "or S.travel.route=="depot"and"DEPOT FLIGHT to "or S.travel.route=="spread"and"GROUP APPROACH to "or"FLYING to ")..C.pos(target))
 undoProbe();gpscheck()
 if S.travel.route=="spread"and P.x==target.x and P.z==target.z then
  vertical(target.y)
 else
  vertical(S.travel.level or S.job.cruise);if not heading then calibrate()end;horiz(target.x,target.z);vertical(target.y)
 end
 gpscheck();assert(C.eq(P,target),"Flight GPS mismatch");S.travel.arrived=true;save()
 waitRpc("flight_done",{nonce=nonce,route=S.travel.route});S.travel=nil;save()
end
-- Repair pickup imbalances without discarding materials or guessing slots.
-- The intent survives an interruption before any surplus is returned.
local function pickupRepair()
 if not S.pickupRepair then S.pickupSeq=(S.pickupSeq or 0)+1;S.pickupRepair=S.pickupSeq;save()end
end
local function recallPickup(j)
 gpscheck();assert(C.eq(P,j.dockPos),"Pickup recall requires assigned dock")
 -- Return all unconsumed pickup cargo to the reserved chest, not to void.
 for i=1,16 do
  turtle.select(i)
  while turtle.getItemCount(i)>0 do
   control();local before=turtle.getItemCount(i);turtle.dropDown()
   if turtle.getItemCount(i)>=before then set("Waiting for space to return pickup");sleep(1)end
  end
 end
 waitRpc("pickup_abort",{cargo=inv()})
 j.forceRestage=true;S.pickupRepair=nil
 S.recalled={resume="TO_DOCK",level=j.depotCruise};S.phase="RECALL";save()
 return false
end
local function pickupExpected(j)
 local need={};for _,w in ipairs(j.slots)do need[w.key]=(need[w.key]or 0)+w.count end
 while true do
  control()
  if recallRequested then return recallPickup(j)end
  local got=inv()
  for k,n in pairs(got)do
   local extra=n-(need[k]or 0)
   if extra>0 then
    pickupRepair()
    for i=16,1,-1 do
     if extra<=0 then break end
     local it=turtle.getItemDetail(i)
     if C.key(it)==k then
      control();gpscheck();assert(C.eq(P,j.dockPos),"Return surplus only at assigned dock")
      turtle.select(i);local before=turtle.getItemCount(i)
      turtle.dropDown(math.min(extra,before))
      local q=before-turtle.getItemCount(i);assert(q>=0,"Uncertain surplus return")
      extra=extra-q
      if q==0 then set("Waiting for space to return excess "..k);sleep(1)end
     end
    end
   end
  end
  got=inv()
  local surplus=false;for k,n in pairs(got)do if n>(need[k]or 0)then surplus=true;break end end
  if surplus then sleep(1)
  elseif S.pickupRepair then
   -- The host knows the actual remaining manifest and re-stages it in the
   -- owned dock. This also recovers a pickup that ran out of staged stock.
   gpscheck();assert(C.eq(P,j.dockPos),"Pickup repair requires assigned dock")
   local r=waitRpc("pickup_reconcile",{nonce=S.pickupRepair,cargo=got})
   if r.status=="RECALL"then return recallPickup(j)end
   S.pickupRepair=nil;save()
  elseif equal(got,need)then return true
  else
   control()
   local want;for _,w in ipairs(j.slots)do if (got[w.key]or 0)<need[w.key]then want=w.key;break end end
   assert(want,"Missing pickup manifest key")
   local slot
   for i=1,16 do local it=turtle.getItemDetail(i);if C.key(it)==want and turtle.getItemSpace(i)>0 then slot=i;break end end
   if not slot then for i=1,16 do if turtle.getItemCount(i)==0 then slot=i;break end end end
   if not slot then pickupRepair();set("Rechecking full pickup inventory");sleep(1)
   else
    turtle.select(slot)
    -- Limit the request to this key's deficit, never the sum of all deficits.
    local q=math.min(64,need[want]-(got[want]or 0),turtle.getItemSpace(slot))
    local ok=turtle.suckDown(q)
    if not ok or equal(got,inv())then pickupRepair();set("Rechecking missing staged cargo");sleep(1)end
   end
  end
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
-- Only plain, explicitly understood blocks may be dug in repair mode.
local safeBreak={}
for _,name in ipairs({"stone","dirt","grass","cobblestone","mossy_cobblestone","sand","gravel","sandstone","red_sandstone","stonebrick","brick_block","planks","wool","glass","stained_glass","stained_glass_pane","stained_hardened_clay","hardened_clay","quartz_block","concrete","glowstone","sea_lantern","snow","clay","coal_ore","iron_ore","gold_ore","diamond_ore","lapis_ore","emerald_ore","nether_brick","end_stone","stone_slab","double_stone_slab","wooden_slab","double_wooden_slab","nether_brick_fence","spruce_fence","birch_fence","jungle_fence","dark_oak_fence","acacia_fence","oak_fence","fence","log","log2","leaves","leaves2"})do safeBreak["minecraft:"..name]=true end
local function observed()
 local ok,b=turtle.inspectDown();if ok then return b end
end
local function same(b,p)
 if not b or b.name~=p.block then return false end
 local m=tonumber(b.metadata or b.damage or 0)
 if p.mode=="leaf"then return m%4==p.meta and math.floor(m/4)%2==1 end
 return m==p.blockmeta
end
local function half(b,p)
 return b and p.mode=="double" and b.name==p.item and (tonumber(b.metadata or b.damage or 0)%8)==p.meta
end
local function water(b)
 return b and (b.name=="minecraft:water"or b.name=="minecraft:flowing_water")
end
local function finishOpening(index)
 if S.openings and S.openings[tostring(index)]then
  S.openings[tostring(index)]=nil;save()
 end
end
local restoringOpenings=false
local function digPlanned(b,index)
 assert(S.job and S.job.repair,"Repair mode disabled")
 assert(not ignored(S.job.palette[S.job.points[index].k].key)or(S.openings and S.openings[tostring(index)]),"Ignored planned block is protected from repair removal")
 assert(safeBreak[b.name] and not water(b),"Protected or unknown block; no automatic removal: "..tostring(b.name))
 local space=false
 for i=1,16 do if turtle.getItemCount(i)==0 then space=true;break end end
 assert(space,"Salvage inventory full; do not abandon the open column")
 control(not asyncControl or not navRedirectSupported);divertFlight()
 if recallRequested and next(S.openings or {})and not S.openings[tostring(index)]then error("USB_RESTORE_RECALL",0)end
 S.openings=S.openings or {}
 S.openings[tostring(index)]=true;save()
 control();local ok,why=turtle.digDown()
 assert(ok or not observed(),"Cannot dig planned obstruction: "..tostring(why))
 local after=observed();assert(not after or water(after),"Dig did not clear planned cell")
 control(not asyncControl or not navRedirectSupported);if recallRequested and not restoringOpenings then error("USB_RESTORE_RECALL",0)end
end
local function selectBlock(p)
 for i=1,16 do if C.key(turtle.getItemDetail(i))==p.key then turtle.select(i);return end end
 error("Missing loaded block "..p.key)
end
local function put(b,p,index)
 local was=observed()
 if same(was,p)then finishOpening(index);return end
 if was and not half(was,p) and not water(was)then
  assert(S.job.repair,"Unexpected block below: "..tostring(was.name).." (repair disabled)")
  digPlanned(was,index);was=observed()
 end
 if p.mode=="gravity"and not observed()then
  -- Probe the support from the empty target, then return above it before placing.
  local origin=P.y;motion(turtle.down,"gravity support probe");P.y=P.y-1;gpscheck()
  local support=observed()
  motion(turtle.up,"gravity support probe return");P.y=P.y+1;gpscheck()
  assert(P.y==origin and support and not water(support)and support.name~="minecraft:lava"and support.name~="minecraft:flowing_lava","Gravity block has no verified support")
 end
 local tries=p.mode=="double"and 2 or 1
 for _=1,tries do
  control(not asyncControl or not navRedirectSupported);divertFlight()
  if recallRequested and next(S.openings or {})and not S.openings[tostring(index)]then error("USB_RESTORE_RECALL",0)end
  selectBlock(p);local ok,e=turtle.placeDown()
  if p.mode=="gravity"then sleep(.25)end
  local now=observed()
  if same(now,p)then finishOpening(index);return end
  assert(p.mode=="double"and half(now,p),"Placement state mismatch: "..tostring(e or(now and now.name)))
 end
 error("Double slab did not reach expected final block state")
end
local rememberObstacle
local function verticalForBuild(target)
 if not S.job.repair then vertical(target);return end
 -- Only descend through as-yet-unfinished planned cells in this exact
 -- column. All removed cells are already included in the reserved manifest.
 while P.y>target do
  control();divertFlight();if recallRequested and next(S.openings or {})then error("USB_RESTORE_RECALL",0)end
  local yy=P.y-1
  local actual=observed()
  if actual and not water(actual)then
   local index
   for i=S.cursor+1,#S.job.points do local b=S.job.points[i]
    if b.x==P.x and b.z==P.z and b.y==yy then index=i;break end
   end
   if not index then if rememberObstacle then rememberObstacle(yy,P.z,actual)end;error("Unplanned obstruction in descent path; no block removed")end
   digPlanned(actual,index)
  end
  motion(turtle.down,"repair descent");P.y=P.y-1;gpscheck()
 end
 vertical(target)
end
-- Cached observations are scoped to this job and never treated as authority
-- for destructive actions. A route is confined to the owned X/chunk strip.
local navJob,navIndex,navBlocked,navBlockedAt
local function navInit()
 local j=S.job
 if navJob~=j then
  navJob=j;navIndex={};navBlocked={};navBlockedAt={}
  for i,b in ipairs(j.points)do navIndex[b.y..":"..b.z]=i end
 end
 local a=j.points[1];local z0=math.floor(a.z/16)*16
 return a.x,z0,z0+15,j.cruise-1
end
local function navOwn(p)
 if not S.job or not p then return false end
 local x,z0,z1,top=navInit()
 return p.x==x and p.z>=z0 and p.z<=z1 and p.y>=1 and p.y<=top
end
local function navKey(y,z)return y..":"..z end
rememberObstacle=function(y,z,b)navInit();local k=navKey(y,z);navBlocked[k]=b;navBlockedAt[k]=os.clock()end
local function expireNav()
 navInit()
 for k,t in pairs(navBlockedAt)do if os.clock()-t>30 then navBlockedAt[k]=nil;navBlocked[k]=nil end end
end
local function navIsBlocked(y,z,temp)
 local k=navKey(y,z);local i=navIndex[k]
 if i and i<=S.cursor and not (S.openings and S.openings[tostring(i)])then return true end
 return navBlocked[k]~=nil or temp[k]==true
end
-- A restart may lose heading while below a roof. Recover it with a
-- journaled, one-block reversible GPS probe, not a 100-block climb.
local function localHeading()
 if heading and not S.localProbe then return end
 if not S.localProbe then
  assert(navOwn(P),"Local heading probe outside assigned strip")
  S.token=S.token+1;S.localProbe={pos=C.xyz(P.x,P.y,P.z),nonce=S.token};save()
 end
 local q=S.localProbe
 if not q.done then
  -- The origin is persisted even if the worker rebooted after stepping out.
  local r=waitRpc("nav_probe",{origin=q.pos,nonce=q.nonce})
  assert(r.status=="OK","Local GPS probe not reserved")
  undoProbe();gpscheck();assert(C.eq(P,q.pos),"Local probe did not return to its origin")
  calibrate();gpscheck();assert(C.eq(P,q.pos),"Local GPS probe origin mismatch")
  q.done=true;save()
 end
 waitRpc("nav_probe_done",{nonce=q.nonce});S.localProbe=nil;save()
 if not heading then control();divertFlight();return localHeading()end
end
local function navStep(y,z,temp)
 assert(navOwn(P),"Local path left its assigned strip")
 local x,z0,z1,top=navInit()
 assert(y>=1 and y<=top and z>=z0 and z<=z1 and math.abs(P.y-y)+math.abs(P.z-z)==1,"Bad local path step")
 local fn,inspect
 if y>P.y then fn=turtle.up;inspect=turtle.inspectUp
 elseif y<P.y then fn=turtle.down;inspect=turtle.inspectDown
 else
  if not heading then localHeading()end
  control();divertFlight();face(z>P.z and 3 or 1)
  fn=turtle.forward;inspect=turtle.inspect
 end
 local before=C.xyz(P.x,P.y,P.z);control();divertFlight()
 local ok,why=fn()
 if ok then P.y=y;P.z=z;return true end
 gpscheck();assert(C.eq(P,before),"Failed movement changed GPS position")
 assert(turtle.getFuelLevel()=="unlimited"or turtle.getFuelLevel()>0,"Out of fuel while routing")
 local k=navKey(y,z)
 local found,block=false,nil
 if inspect then local called,a,b=pcall(inspect);if called then found,block=a,b end end
 if found and block and not water(block)then rememberObstacle(y,z,block)
 else temp[k]=true;sleep(.1)end
 return false
end
local function routeLocal(gy,gz,attempts)
 assert(navOwn(P),"Cannot route outside the assigned strip")
 local _,z0,z1,top=navInit();local temp={}
 local bottom=math.max(1,math.min(P.y,gy));local failures,steps=0,0
 local maxSteps=2*top+48
 while failures<(attempts or 64)and steps<=maxSteps do
  if P.y==gy and(not gz or P.z==gz)then return true end
  local path=C.localPath(P.y,P.z,gy,gz,bottom,top,z0,z1,function(y,z)return navIsBlocked(y,z,temp)end)
  if not path and bottom>1 then bottom=1
  elseif not path then return false
  else
   local success=true
   for _,q in ipairs(path)do
    if not navStep(q.y,q.z,temp)then failures=failures+1;success=false;break end
    steps=steps+1;if steps>maxSteps then return false end
   end
   if success then gpscheck();assert(navOwn(P)and P.y==gy and(not gz or P.z==gz),"Local GPS target mismatch");return true end
  end
 end
 return false
end
local function escapeStrip()
 if not S.travel and navOwn(P)and P.y<S.job.cruise-1 then
  assert(not next(S.openings or {}),"Close repair openings before leaving the strip")
  expireNav();set("CLEAR WAY OUT");assert(routeLocal(S.job.cruise-1,nil,96),"No safe air path out of build strip; protected blocks retained")
  gpscheck()
 end
end
local function futureAt(y,z)
 local i=navIndex[navKey(y,z)]
 return i and i>S.cursor
end
-- If a block is already correct but its overhead placement cell is
-- enclosed, verify the actual block from an accessible side. No need to
-- open a correctly built roof merely to inspect the cell below it.
local function sideMatches(b,p)
 if not turtle.inspect or next(S.openings or {})then return false end
 local _,z0,z1=navInit()
 for _,z in ipairs({b.z-1,b.z+1})do
  if z>=z0 and z<=z1 and routeLocal(b.y,z,12)then
   if not heading then localHeading()end
   face(b.z>P.z and 3 or 1)
   control(not asyncControl or not navRedirectSupported);divertFlight()
   gpscheck();assert(P.x==b.x and P.y==b.y and P.z==z,"Side inspection GPS mismatch")
   local ok,actual=turtle.inspect()
   if ok and same(actual,p)then return true end
  end
 end
 return false
end
local function navigateBuild(b,p)
 assert(navOwn(P)and P.x==b.x,"Build movement outside assigned strip")
 expireNav();local target=b.y+1
 if next(S.openings or {})then
  assert(P.z==b.z,"Restore all open repair cells before changing columns")
  verticalForBuild(target);return
 end
 if P.y==target and P.z==b.z then return end
 -- Usually only a few steps: stay at the local height and seek the exact
 -- placement cell. Climb or descend only when its shortest air path requires it.
 set("LOCAL BUILD PATH")
 if routeLocal(target,b.z,64)then return end
 if sideMatches(b,p)then return true end
 if not S.job.repair then error("No clear local route to next block; no blocks removed")end
 -- A future planned roof at the placement cell may need a temporary opening.
 -- Try the nearest accessible approach above it, without removing anything
 -- outside the task. The established repair journal restores every opening.
 local _,_,_,top=navInit()
 for y=target+1,math.min(top,target+12)do
  local blocked=navBlocked[navKey(y-1,b.z)]
  if blocked and(not futureAt(y-1,b.z)or not safeBreak[blocked.name])then error("Protected obstruction above planned block: "..tostring(blocked.name))end
  if not navIsBlocked(y,b.z,{})and routeLocal(y,b.z,24)then verticalForBuild(target);return end
 end
 -- Only genuine obstruction triggers the legacy high-plane fallback.
 -- Find a clear escape instead of blindly trying to climb through a roof.
 escapeStrip()
 assert(routeLocal(top,b.z,48),"No clear approach above planned column")
 verticalForBuild(target)
end
-- Restore only the cells already opened, bottom-to-top, before a DEPOT
-- recall. There is no need to finish unrelated remaining column points.
local function restoreForRecall()
 local j=S.job;local pending={}
 for k in pairs(S.openings or {})do local i=assert(tonumber(k));pending[#pending+1]=i end
 table.sort(pending,function(a,b)return j.points[a].y<j.points[b].y end)
 set("CLOSING REPAIR BEFORE DEPOT");gpscheck()
 restoringOpenings=true
 local ok,e=pcall(function()
  for _,i in ipairs(pending)do
   local b=j.points[i];assert(b.x==P.x and b.z==P.z,"Open repair outside current column")
   vertical(b.y+1);gpscheck();assert(P.x==b.x and P.z==b.z and P.y==b.y+1,"Restore GPS mismatch")
   put(b,j.palette[b.k],i)
  end
 end)
 restoringOpenings=false;if not ok then error(e,0)end
 assert(not next(S.openings or {}),"Repair restoration incomplete")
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
 assert(C.eq(P,S.park)and not S.travel and not S.probe and not S.localProbe and not S.groupProbe and not next(S.openings or {})and (not S.job or S.phase=="RECALLED"),"Cannot update a moving worker")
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
-- Park independently of unfinished work. A checkpoint keeps the original
-- job, cargo, cursor and phase; no unacknowledged task/repair hole is discarded.
local function maybeRecall(resume,level)
 if not recallRequested or S.travel or next(S.openings or {})then return false end
 S.recalled={resume=resume,level=level};S.phase="RECALL";save();return true
end
local function recallStep()
 if S.phase=="RECALL"then
  assert(S.recalled and not next(S.openings or {}),"Cannot recall with an open repair column")
  set("RETURNING TO DEPOT")
  if S.recalled.directColumn and not S.travel then
   gpscheck();assert(P.x==S.park.x and P.z==S.park.z,"Recall park column changed");vertical(S.park.y);gpscheck();assert(C.eq(P,S.park),"Not at assigned park")
  else escapeStrip();travel(S.park,S.recalled.level)end
  S.phase="RECALLED";save()
 end
 assert(S.phase=="RECALLED"and S.recalled,"Missing recall checkpoint")
 gpscheck();assert(C.eq(P,S.park),"Not at assigned park")
 set("PARKED / SAVED")
 waitRpc("recall_parked")
 while true do
  local r=rpc("poll")
  if r.status=="UPDATE"then update(r)end
  if r.status=="GO"and not r.recall then
   if r.regroup then
    local rr=r.regroup;assert(rr.task==S.job.task and rr.cursor==S.cursor,"Regroup checkpoint differs")
    S.job.group=rr.group;S.job.resumeCursor=rr.cursor;S.groupLeg=nil
    if rr.mode=="load"then assert(empty()and S.cursor==0 and rr.group,"Regroup loading requires empty parked worker");S.phase="STAGE"
    elseif rr.mode=="carry"then assert(rr.group and S.cursor<#S.job.points,"Regroup carry requires unfinished work");S.phase="ASSEMBLE"
    elseif rr.mode=="cleanup"then assert(not rr.group and S.cursor==#S.job.points,"Regroup cleanup requires completed work");S.phase="RETURN_REQUEST"
    else error("Invalid regroup mode")end
   else S.phase=S.recalled.resume end
   S.recalled=nil;save();lastControl=os.clock();return
  end
  sleep(1)
 end
end
local function groupTarget(leg)
 local p=S.park;local g=assert(S.job.group)
 local height=leg>=6 and (g.backLevel or g.level)or g.level
 if leg==1 or leg==8 then return C.xyz(p.x,height,p.z)
 elseif leg==2 or leg==7 then return C.xyz(p.x+g.dx,height,p.z)
 elseif leg==3 or leg==6 then return C.xyz(p.x+g.dx,height,p.z+g.dz)
 elseif leg==9 then return p end
 error("Invalid convoy leg")
end
-- Face the first flight leg while still at the park/return assembly point.
-- Turning never needs an empty neighboring block. A rebooted worker with an
-- unknown heading still uses the coordinated GPS recovery above the build.
local function faceDeparture(back)
 if not heading then return end
 local g=assert(S.job.group)
 if back then
  if g.dz~=0 then face(g.dz>0 and 1 or 3)
  elseif g.dx~=0 then face(g.dx>0 and 4 or 2)end
 else
  if g.dx~=0 then face(g.dx>0 and 2 or 4)
  elseif g.dz~=0 then face(g.dz>0 and 3 or 1)end
 end
end
local function groupAbort(resume)
 if recallRequested then
  S.groupLeg=nil;assert(maybeRecall(resume));return true
 end
 if groupCancelled then S.groupLeg=nil;S.phase=resume;save();return true end
 return false
end
-- Normally heading survives loading and staging. A reboot during a convoy
-- reserves the otherwise empty normal cruise plane for one GPS probe.
local function groupHeading(leg)
 if heading and not S.groupProbe then return true end
 if not S.groupProbe then
  waitRpc("group_probe",{leg=leg})
  if groupCancelled or recallRequested then
   waitRpc("group_probe_done",{leg=leg});return false
  end
  S.groupProbe={leg=leg,x=P.x,z=P.z};save()
 end
 local probe=S.groupProbe
 if not probe.done then
  undoProbe();gpscheck()
  assert(P.x==probe.x and P.z==probe.z,"Convoy GPS probe position changed")
  if S.job.group.tiered then
   -- All peers are held; never descend through another row to calibrate.
   assert(P.y==groupTarget(leg).y,"Tier probe altitude changed");calibrate()
  else vertical(S.job.cruise);calibrate();vertical(groupTarget(leg).y)end
  gpscheck()
  probe.done=true;save()
 end
 waitRpc("group_probe_done",{leg=leg});S.groupProbe=nil;save()
 return not recallRequested and not groupCancelled
end
local function convoy(first,last,resume)
 S.groupLeg=S.groupLeg or first;save()
 while S.groupLeg<=last do
  local leg=S.groupLeg;local p=groupTarget(leg)
  -- A probe journal must be released even if DEPOT arrived mid-probe.
  if S.groupProbe then groupHeading(leg)end
  if groupAbort(resume)then return false end
  waitRpc("group_gate",{leg=leg})
  if groupAbort(resume)then return false end
  gpscheck()
  set("GROUP FLIGHT "..leg.."/10")
  if not C.eq(P,p)then
   if leg==1 or leg==9 then
    assert(P.x==p.x and P.z==p.z,"Convoy vertical column mismatch");vertical(p.y)
   else
    assert(P.y==p.y,"Convoy height mismatch")
    if not groupHeading(leg)then if groupAbort(resume)then return false end;error("Group heading unavailable")end
    if leg==2 or leg==8 then assert(P.z==p.z,"Convoy X lane mismatch")
    else assert(P.x==p.x,"Convoy Z lane mismatch")end
    horiz(p.x,p.z)
   end
  end
  gpscheck();assert(C.eq(P,p),"Convoy position mismatch")
  waitRpc("group_arrive",{leg=leg})
  if groupAbort(resume)then return false end
  S.groupLeg=leg+1;save()
 end
 return true -- Keep final leg checkpoint until the next phase is durable.
end
local function runJob()
 local j=S.job
 if S.localProbe then localHeading()end
 if S.phase=="RECALL"or S.phase=="RECALLED"then recallStep();return end
 local function applyStage(r)
  if r.status=="FINISHED"then
   assert(C.eq(P,S.park)and empty(),"Cannot finish an ignored batch away from park or with cargo")
   S.job=nil;S.cursor=0;S.phase="IDLE";S.status="READY";save();return false
  end
  if r.slots and r.amounts then j.slots=r.slots;j.amounts=r.amounts end
  if r.dock and r.dockPos then j.dock=r.dock;j.dockPos=r.dockPos;j.depotCruise=r.depotCruise end
  j.skipVersion=ignoredVersion;j.forceRestage=nil;save();return true
 end
 if S.phase=="STAGE"then
  local r=waitRpc("stage",{routeRepair=not j.depotCruise and C.eq(P,S.park)and S.cursor==0 and empty()});if r.status=="RECALL"then assert(maybeRecall("STAGE"));return end
  if not applyStage(r)then return end;S.phase="TO_DOCK";save()
 end
 if S.phase=="TO_DOCK"then
  if C.eq(P,S.park)and maybeRecall("TO_DOCK")then return end
  if not S.travel and C.eq(P,S.park)and (j.forceRestage or not j.depotCruise or skipSupported and j.skipVersion~=ignoredVersion)then
   local r=waitRpc("stage",{routeRepair=not j.depotCruise and S.cursor==0 and empty()});if r.status=="RECALL"then assert(maybeRecall("TO_DOCK"));return end
   if not applyStage(r)then return end
  end
  travel(j.dockPos,j.depotCruise);j.fuelAtDock=turtle.getFuelLevel()=="unlimited"and j.fuelBefore or turtle.getFuelLevel();S.phase="PICKUP";save()
 end
 if S.phase=="PICKUP"then
  gpscheck();assert(C.eq(P,j.dockPos),"Interrupted pickup not at dock")
  if not pickupExpected(j)then return end
  waitRpc("loaded",{cargo=inv()});S.pickupRepair=nil;S.phase="REFUEL";save()
 end
 if S.phase=="REFUEL"then
  refuel(j);S.phase=j.group and "ASSEMBLE"or"FIRST";save()
  if not j.group and maybeRecall("FIRST",j.depotCruise)then return end
 end
 if S.phase=="ASSEMBLE"then
  -- Loaded members free the physical loading chest before waiting for
  -- the rest of the cohort, so 16 chests may supply a 64-worker wave.
  travel(S.park,j.depotCruise);gpscheck()
  faceDeparture(false);waitRpc("group_assembled");S.phase="GROUP_LAUNCH";save()
 end
 if S.phase=="GROUP_LAUNCH"then
  if groupAbort("FIRST")then return end
  set("LOADED / WAITING FOR GROUP");waitRpc("group_gate",{leg=1})
  if groupAbort("FIRST")then return end
  S.phase="CONVOY_OUT";save()
 end
 if S.phase=="CONVOY_OUT"then
  if not convoy(1,3,"FIRST")then return end
  waitRpc("group_gate",{leg=4});if groupAbort("FIRST")then return end
  S.groupLeg=nil;S.phase="FIRST";save()
 end
 if S.phase=="FIRST"then
  if not S.travel and (C.eq(P,S.park)or C.eq(P,j.dockPos))and maybeRecall("FIRST",C.eq(P,j.dockPos)and j.depotCruise or nil)then return end
  local b=j.points[(j.resumeCursor or 0)+1] or j.points[1];travel(C.xyz(b.x,j.cruise-1,b.z),nil,j.group and not groupCancelled and C.eq(P,groupTarget(3)))
  waitRpc("departed");S.phase=j.group and not groupCancelled and "GROUP_BUILD_GATE"or"BUILD";save()
 end
 if S.phase=="GROUP_BUILD_GATE"then
  if groupAbort("BUILD")then return end
  set("WAIT ALL AT BUILD");waitRpc("group_gate",{leg=5})
  if groupAbort("BUILD")then return end
  S.phase="BUILD";save()
 end
 if S.phase=="BUILD"then
  while S.cursor<#j.points do
   if S.repairRecovery or recallRequested and next(S.openings or {})then
    restoreForRecall();S.repairRecovery=nil;save()
   end
   if maybeRecall("BUILD")then return end
   local b=j.points[S.cursor+1];local p=j.palette[b.k]
   -- Preserve exact task order/cursor and never touch an ignored block
   -- except when a previously journaled repair opening must be restored.
   if ignored(p.key)and not (S.openings and S.openings[tostring(S.cursor+1)])then
    if S.travel then travel(S.travel.target)end;control();divertFlight();set("SKIPPED "..p.key)
   else
    if S.travel or not navOwn(P)then travel(C.xyz(b.x,j.cruise-1,b.z))end
    local verified=navigateBuild(b,p)
    if not verified then
     set("BUILDING");gpscheck()
     assert(P.x==b.x and P.z==b.z and P.y==b.y+1,"Placement GPS mismatch")
     put(b,p,S.cursor+1)
    else set("VERIFIED EXISTING BLOCK")end
   end
   S.cursor=S.cursor+1;save()
  end
  assert(not next(S.openings or {}),"A planned opening is not restored; leaving task is unsafe")
  S.phase=j.group and not groupCancelled and "GROUP_WORKDONE"or"RETURN_REQUEST";save()
 end
 if S.phase=="GROUP_WORKDONE"then
  if groupAbort("RETURN_REQUEST")then return end
  set("DONE / WAITING FOR GROUP");waitRpc("group_workdone")
  if groupAbort("RETURN_REQUEST")then return end
  S.phase="GATHER_BACK";save()
 end
 if S.phase=="GATHER_BACK"then
  if not S.travel and groupAbort("RETURN_REQUEST")then return end
  escapeStrip();travel(groupTarget(6),nil,true);gpscheck();faceDeparture(true);set("ASSEMBLING RETURN GROUP");waitRpc("group_back_ready")
  if groupAbort("RETURN_REQUEST")then return end
  S.phase="CONVOY_BACK";save()
 end
 if S.phase=="CONVOY_BACK"then
  if not convoy(7,9,"RETURN_REQUEST")then return end
  waitRpc("group_gate",{leg=10});if groupAbort("RETURN_REQUEST")then return end
  S.groupLeg=nil;S.phase="RETURN_REQUEST";save()
 end
 if S.phase=="RETURN_REQUEST"then
  escapeStrip() -- Do not reserve a physical return chest while still navigating out of the building.
  local r=waitRpc("return",{cargo=inv()});if r.status=="RECALL"then assert(maybeRecall("RETURN_REQUEST"));return end;j.returnPos=r.dockPos;S.phase="RETURN_DOCK";save()
 end
 if S.phase=="RETURN_DOCK"then
  escapeStrip();travel(j.returnPos,C.eq(P,S.park)and j.depotCruise or (S.travel and S.travel.route=="depot"and S.travel.level or nil));S.phase="DUMP";save()
 end
 if S.phase=="DUMP"then
  gpscheck();assert(C.eq(P,j.returnPos),"Not at return dock");dump();assert(empty(),"Cargo remains");S.phase="PARK";save()
 end
 if S.phase=="PARK"then travel(S.park,j.depotCruise);S.phase="FINISH";save()end
 if S.phase=="FINISH"then
  gpscheck();waitRpc("finish");S.job=nil;S.cursor=0;S.phase="IDLE";S.status="READY";save()
 end
end
local function workLoop()
while true do
 local ok,e=pcall(function()
  gpscheck()
  if S.job then
   if S.phase~="FINISH"and S.phase~="RECALLED"then control(true)end;runJob()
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
  if S.phase=="BUILD"and next(S.openings or {})and tostring(e):find("Unplanned obstruction",1,true)then S.repairRecovery=true;save()end
  if tostring(e)=="USB_RECALL_DIVERT"or tostring(e)=="USB_RESTORE_RECALL"then set("DEPOT RECALL");sleep(0)else set("BLOCKED: "..tostring(e));sleep(2)end
 end
end

end
local function listenControl()
 while true do
  local id,r=rednet.receive(C.proto)
  if id==S.host and type(r)=="table"and r.kind=="control"and type(r.controlEpoch)=="number"then acceptControl(r)end
 end
end
if asyncControl then parallel.waitForAny(workLoop,listenControl)else workLoop()end
