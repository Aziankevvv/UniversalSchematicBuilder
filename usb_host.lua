-- Universal Schematic Builder host v0.3 | Short row-based depot routes
local C=dofile("usb_common.lua")
local A={...};local base="usb_host_state"
local S=C.load(base);local function save()C.save(base,S)end
local function words(s)local t={};for w in s:gmatch("%S+")do t[#t+1]=w end;return t end
local function workerIDs(input)
 local ids,seen={},{}
 local function add(id)
  assert(id and id>=0 and id<=2147483647 and id==math.floor(id),"Invalid worker ID")
  assert(not seen[id],"Duplicate worker ID "..id)
  assert(#ids<64,"Enter at most 64 worker IDs")
  seen[id]=true;ids[#ids+1]=id
 end
 local tokens=words(input)
 if tokens[1]=="range"then
  assert(#tokens==3 and tokens[2]:match("^%d+$")and tokens[3]:match("^%d+$"),"Usage: range FIRST LAST")
  tokens={tokens[2].."-"..tokens[3]}
 end
 for _,token in ipairs(tokens)do
  local lo,hi=token:match("^(%d+)%-(%d+)$")
  if lo then
   lo,hi=tonumber(lo),tonumber(hi)
   assert(lo<=2147483647 and hi<=2147483647 and lo<=hi and hi-lo+1<=64-#ids,"Invalid range or more than 64 IDs")
   for id=lo,hi do add(id)end
  else
   assert(token:match("^%d+$"),"Use IDs or ranges, e.g. 1-64")
   add(tonumber(token))
  end
 end
 assert(#ids>=1,"Enter at least one worker ID")
 return ids
end
local function ask(q,default)
 print(q..(default and (" ["..default.."]")or ""));local s=read();if s==""then return default end;return s
end
local function yes(q)return ask(q.." Type YES to confirm:")=="YES"end
local function fresh()return {ids={},parks={},docks={},sources={},ready={},reports={},jobs={},done={},leases={},active=false,confirmed=false,seq=0}end
local function chooseSetup()
 term.clear();term.setCursorPos(1,1);print("UNIVERSAL SCHEMATIC BUILDER");print("Select setup mode:")
 print("[1] NEW SETUP");print("[2] ECLIPSE LUNA IMPORT")
 while true do
  local e,a,x,y=os.pullEvent()
  if e=="char"and(a=="1"or a=="2")then return a end
  if e=="mouse_click"and y==3 then return "1"end
  if e=="mouse_click"and y==4 then return "2"end
 end
end
local function isVoid(n)return type(n)=="string"and n:match("^railcraft:chest_void_%d+$")~=nil end
local function validateConfig(s)
 local used,positions,names={},{},{}
 assert(#s.ids>=1 and #s.ids<=64,"Enter 1-64 distinct worker IDs")
 for _,id in ipairs(s.ids)do
  assert(id>=0 and id~=os.getComputerID()and id~=s.preview and not used[id],"Duplicate or invalid worker ID")
  used[id]=true;local p=assert(s.parks[id],"Missing park")
  assert(p.y>=1 and p.y<253,"Invalid park height")
  local k=("%d:%d"):format(p.x,p.z);assert(not positions[k],"Park columns overlap");positions[k]=true
 end
 assert(#s.docks>=1 and #s.docks<=16,"Enter 1-16 docks")
 for _,d in ipairs(s.docks)do
  assert(not isVoid(d.name),"Void chest cannot be a loading dock");assert(not names[d.name],"Duplicate dock");names[d.name]=true
  local k=("%d:%d"):format(d.pos.x,d.pos.z);assert(not positions[k],"Dock and park columns overlap");positions[k]=true
  assert(d.pos.y>=1 and d.pos.y<=252,"Invalid dock height")
  C.list(d.name);assert(peripheral.call(d.name,"size")>=32,"Dock needs >=32 slots")
  assert(not d.name:find("condenser",1,true),"Condenser cannot be a loading dock")
  s.sources[d.name]=nil
 end
end
local function parsedXYZ(v)
 local a=words(assert(v,"Missing coordinates"));assert(#a==3,"Enter X Y Z");return C.xyz(a[1],a[2],a[3])
end
local function packedParks(ids,a,b)
 assert(a.y==b.y,"Parking corners must be at the same height")
 local x0,x1=math.min(a.x,b.x),math.max(a.x,b.x)
 local z0,z1=math.min(a.z,b.z),math.max(a.z,b.z)
 assert((x1-x0+1)*(z1-z0+1)==#ids,"Parking rectangle must have exactly "..#ids.." adjacent slots")
 local parks,i={},1
 for z=z0,z1 do for x=x0,x1 do parks[ids[i]]=C.xyz(x,a.y,z);i=i+1 end end
 return parks
end
local function setup(mode)
 assert(not S,"Already configured. Preserve existing USB checkpoints.")
 local n=fresh()
 if mode=="new"then
  term.clear();term.setCursorPos(1,1);print("UNIVERSAL SCHEMATIC BUILDER");print("NEW SETUP | Guided installation");print("[ START SETUP ]   [ CANCEL ]")
  while true do local e,k,x,y=os.pullEvent()
   if e=="char"and (k:lower()=="s"or k:lower()=="y")or e=="mouse_click"and y==3 and x<=15 then break end
   if e=="char"and (k:lower()=="q"or k:lower()=="n")or e=="mouse_click"and y==3 and x>15 then print("Cancelled");return end
  end
 end
 if mode=="2"or mode=="eclipse"then
  local legacy=assert(C.load("luna_group_host_state"),"No Eclipse Luna Group host state on this computer")
  assert(not legacy.active and not legacy.lease and not next(legacy.dockLeases or {})and not next(legacy.returnLeases or {})and not next(legacy.earlyFlights or {})and not legacy.depotSweep and not legacy.setupLease,"Return and park the Eclipse fleet, finish dock transfers and pause first")
  local profile=C.profile()
  local known=os.getComputerID()==profile.host and #legacy.ids==#profile.ids
  local wanted={};for _,id in ipairs(profile.ids)do wanted[id]=true end
  assert(#legacy.ids==64,"Expected 64 actual Eclipse workers")
  for i,id in ipairs(legacy.ids)do
   if not wanted[id]then known=false end;wanted[id]=nil
   local p=legacy.parks[i];local report=legacy.reports[id]
   assert(report and C.eq(report.pos,p),"Worker "..id.." is not confirmed at its park")
   n.ids[#n.ids+1]=id;n.parks[id]=C.xyz(p.x,p.y,p.z)
  end
  for _,d in ipairs(legacy.docks or {})do n.docks[#n.docks+1]={name=d.pickup,pos=C.xyz(d.pos.x,d.pos.y+1,d.pos.z)}end
  assert(#n.docks==16,"Expected sixteen configured Eclipse docks")
  for name,r in pairs(legacy.sources or {})do n.sources[name]={size=r.size,condenser=r.condenser or false,target=r.target}end
  n.preview=legacy.remote and C.integer(legacy.remote.id)or(known and profile.pocket or nil)
  assert(n.preview==nil or(n.preview>=0 and n.preview~=os.getComputerID()),"Invalid imported preview ID")
  n.chatowner=known and "Aziankevvv"or nil
  validateConfig(n)
  print("Imported 64 actual worker IDs, 16 docks, parks, source inventories.")
  print("Eclipse checkpoint is READ ONLY. Do not run both systems together.")
  assert(yes("All old programs stopped, fleet parked and inventories empty?"),"Cancelled")
 else
  print("NEW SETUP | Host ID "..os.getComputerID())
  print("List all worker computer IDs. Use 'id' on each Turtle.")
  local ids=workerIDs(ask("Worker IDs or ranges (e.g. 1-64 or 1 2 3):"))
  local anchor=parsedXYZ(ask("First park X Y Z:"))
  local layout=assert(ask("Parking columns or AUTO for a packed rectangle",tostring(math.min(8,#ids))))
  n.ids=ids
  if layout:upper()=="AUTO"then
   local last=parsedXYZ(ask("Opposite park corner X Y Z:"))
   n.parks=packedParks(ids,anchor,last);n.autoPark=true
   print("Park slots reserved. Unregistered worker IDs will be matched by actual GPS coordinates.")
  else
   local columns=assert(C.integer(layout),"Invalid column count")
   assert(columns>=1 and columns<=64,"Invalid column count")
   for i,id in ipairs(ids)do n.parks[id]=C.xyz(anchor.x+2*((i-1)%columns),anchor.y,anchor.z+2*math.floor((i-1)/columns))end
  end
  local dockInput=assert(ask("Loading chests: number (1-16) or crystal ID range (e.g. 100-115)","1"))
  local first,last=dockInput:match("^(%d+)%-(%d+)$")
  if first then
   first,last=C.integer(first),C.integer(last)
   assert(first and last and first>=0 and last<=2147483647 and last-first>=1 and last-first<16,"Enter a range of 2-16 consecutive Crystal Chest IDs")
   local count=last-first+1
   print("Found range: "..count.." Crystal Chests. Check the physical ID order.")
   local a=parsedXYZ(ask("First CHEST block X Y Z ("..first.."):"))
   local b=parsedXYZ(ask("Last CHEST block X Y Z ("..last.."):"))
   local dx,dz=b.x-a.x,b.z-a.z
   assert(a.y==b.y and (dx==0 or dz==0)and math.abs(dx)+math.abs(dz)==count-1,"Chest endpoints must form one adjacent, level row of "..count)
   local seen={}
   for _,name in ipairs(peripheral.getNames())do
    local suffix=name:match("^minecraft:ironchest_crystal_(%d+)$")
    if suffix then seen[tonumber(suffix)]=name end
   end
   for i=0,count-1 do
    local name=assert(seen[first+i],"Crystal Chest not connected: "..(first+i))
    local p=C.xyz(a.x+dx*i/(count-1),a.y+1,a.z+dz*i/(count-1))
    C.list(name);assert(peripheral.call(name,"size")>=32,"Dock needs >=32 slots: "..name)
    n.docks[i+1]={name=name,pos=p}
    print(name.." => chest "..C.pos(C.xyz(p.x,p.y-1,p.z)))
   end
   assert(yes("Confirm the physical chest order and coordinates?"),"Cancelled")
  else
   local nd=assert(C.integer(dockInput));assert(nd>=1 and nd<=16)
   print("Use 'peripherals' to match wired names to chests.")
   for i=1,nd do
    local name=ask("Dock "..i.." peripheral name:")
    local p=parsedXYZ(ask("Chest coordinates X Y Z:"));p.y=p.y+1
    n.docks[i]={name=name,pos=p}
   end
  end
  local p=ask("Optional preview/Pocket computer ID, or 'none'","none")
  if p~="none"then n.preview=assert(C.integer(p));assert(n.preview>=0 and n.preview~=os.getComputerID())end
  for _,name in ipairs(words(ask("Resource chest peripheral names (space-separated), or NONE","NONE")))do
   if name~="NONE"then
    assert(not isVoid(name),"Configure Void Chest separately");assert(not name:find("condenser",1,true),"Register condensers after setup")
    C.list(name);n.sources[name]={size=peripheral.call(name,"size")}
   end
  end
  validateConfig(n)
  if n.autoPark then print("Provisional ID order; real parking coordinates are assigned when workers register.")end
  for _,id in ipairs(n.ids)do print(id.." => "..C.pos(n.parks[id]))end
  assert(yes("Save this setup?"),"Cancelled")
 end
 S=n;save();save();print("Setup saved. Run usb_host run; register workers with usb_worker setup HOST_ID.")
end
local cmd=A[1]or"help"
if cmd=="setup"then setup(A[2]or chooseSetup());return end
if cmd=="profile"then local p=C.profile();print("Host "..p.host.." Pocket "..p.pocket);print(table.concat(p.ids," "));return end
local function help()
 print("usb_host setup [new|eclipse] | profile")
 print("usb_host import NAME RAW_GITHUB_URL [waterless|structure]")
 print("usb_host repair on|off (before confirm)")
 print("usb_host projects | select NAME | place X Y Z ROT [mirror]")
 print("usb_host plan | confirm | run | positions | status")
 print("usb_host parkauto (before worker registration)")
 print("usb_host store PERIPHERAL | condenser PERIPHERAL ITEM@META")
 print("usb_host void PERIPHERAL YES | void off | void status")
 print("usb_host group on|off|status")
 print("usb_host skip ITEM@META | skip status")
 print("usb_host preview ID | remote ID|off | chatowner NAME | updateworkers | rollout on|off | autoalign on|off")
end
if cmd=="help"then help();return end
assert(S,"Run usb_host setup first")
local function idle()
 assert(not S.active and not next(S.jobs)and not S.flight and not next(S.airFlights or {}) and not next(S.localProbes or {}) and not next(S.depotFlights or {}) and not next(S.leases),"Pause; all active jobs must finish and workers park")
end
if cmd=="parkauto"then
 idle();assert(not next(S.ready)and not S.confirmed,"Cannot remap a registered or confirmed fleet")
 local a=parsedXYZ(ask("First corner X Y Z:"));local b=parsedXYZ(ask("Opposite corner X Y Z:"))
 local proposed=packedParks(S.ids,a,b)
 local copy={};for k,v in pairs(S)do copy[k]=v end;copy.parks=proposed
 validateConfig(copy)
 assert(yes("Save auto-assigned parking rectangle?"),"Cancelled")
 S.parks=proposed;S.autoPark=true;save();save();print("Updated parks. Worker registrations use GPS.");return
end
local function name(v)assert(type(v)=="string"and #v<=48 and v:match("^[%w_-]+$"),"Use a short project name");return v end
local function path(v)return "usb_project_"..name(v)..".usb"end
if cmd=="import"then
 idle();local nm=name(A[2]);local url=assert(A[3],"Provide a GitHub Raw URL")
 assert(url:match("^https://raw%.githubusercontent%.com/[^/]+/[^/]+/"),"Use a raw.githubusercontent.com file link")
 assert(not fs.exists(path(nm)),"Project exists; choose a different name")
 local data=C.fetch(url)
 if data:sub(1,5)~="USB1\n"and data:sub(1,5)~="USB2\n"then
  local I=dofile("usb_import.lua");local report
  local mode=A[4]and A[4]:lower()
  assert(not mode or mode=="waterless"or mode=="structure","Use waterless, or structure for an explicitly incomplete build")
  if mode=="structure"then assert(yes("STRUCTURAL-ONLY: omit unsupported blocks as well as water and entities?"),"Cancelled")end
  data,report=I.convert(data,{waterless=mode~=nil,structural=mode=="structure"})
  print(report)
 end
 local p=C.parse(data)
 C.writeBytes(path(nm),data);print("Imported "..nm.." | "..p.total.." blocks");return
end
if cmd=="projects"then
 for _,f in ipairs(fs.list("/"))do local n=f:match("^usb_project_([%w_-]+)%.usb$");if n then print(n)end end;return
end
if cmd=="select"then
 idle();assert(not S.confirmed or S.finished,"Existing confirmed project not finished; keep checkpoints")
 local nm=name(A[2]);local p=C.parse(C.bytes(path(nm)))
 S.project=nm;S.hash=p.hash;S.place=nil;S.done={};S.skipItems=nil;S.skipOnly=nil;S.skipVersion=(S.skipVersion or 0)+1;S.finished=false;S.confirmed=false;S.window=nil;save();print("Selected "..nm.." | "..p.total.." blocks");return
end
if cmd=="positions"then for _,id in ipairs(S.ids)do print(id.." => "..C.pos(S.parks[id]))end;return end
if cmd=="status"then print("Project "..tostring(S.project).." active="..tostring(S.active).." confirmed="..tostring(S.confirmed));for _,id in ipairs(S.ids)do local r=S.reports[id]or {};print(id.." "..tostring(r.status or "NOT REGISTERED").." "..C.pos(r.pos))end;return end
if cmd=="chatowner"then idle();assert(A[2]and A[2]:match("^[%w_]+$"),"Enter Minecraft username or off");S.chatowner=A[2]~="off"and A[2]or nil;save();return end
if cmd=="preview"then idle();local id=assert(C.integer(A[2]));assert(not S.parks[id]and id~=os.getComputerID()and id>=0 and id~=S.remoteID,"Invalid preview ID or already configured as remote");S.preview=id;save();return end
if cmd=="remote"then
 if not A[2]then print("Pocket remote: "..tostring(S.remoteID or "OFF").." | Preview: "..tostring(S.preview or "OFF"));return end
 -- Command changes are permitted while paused, even if a checkpointed task remains.
 assert(not S.active,"Pause the host before changing remote authorization")
 local id=A[2]~="off"and assert(C.integer(A[2]),"Enter Pocket computer ID or off")or nil
 assert(not id or(id>=0 and id<=2147483647 and id~=os.getComputerID()and id~=S.preview and not S.parks[id]),"Remote must be a separate computer, not a worker or preview")
 S.remoteID=id;S.remoteLast=nil;save();print("Pocket remote: "..tostring(id or "OFF").." | Preview unchanged: "..tostring(S.preview or "OFF"));return
end
if cmd=="group"then
 if not A[2]or A[2]=="status"then print("Group waves: "..(S.groupMode and "ON"or "OFF"));return end
 assert(not S.active,"Pause and exit the host first")
 assert(A[2]=="on"or A[2]=="off","Use group on|off")
 assert(not S.wave or A[2]=="on","Finish the current wave before disabling group mode")
 S.groupMode=A[2]=="on";save();print(S.groupMode and "Group mode enabled for the next new wave; existing jobs continue safely"or "Group mode disabled");return
end
if cmd=="void"then
 if not A[2]or A[2]=="status"then print("Return-only Void Chest: "..tostring(S.voidChest or "OFF"));return end
 assert(not S.active,"Pause and exit the host first")
 if A[2]=="off"then S.voidChest=nil;save();print("Void disabled");return end
 local n=A[2];assert(isVoid(n),"Use a wired Railcraft Void Chest peripheral")
 assert(not S.sources[n],"Void Chest cannot also be a source")
 for _,d in ipairs(S.docks)do assert(d.name~=n,"Void Chest cannot also be a dock")end
 assert(peripheral.call(n,"size")>0,"Void Chest is not available")
 assert(A[3]=="YES","Permanently destroy only verified returns no longer required: add YES")
 S.voidChest=n;save();print("Return-only Void Chest: "..n..". Enable rollout before RUN.");return
end
if cmd=="store"or cmd=="condenser"then
 -- Sources are not job-owned: only the destination dock and its exact
 -- manifest are leased. Adding or refreshing a source while stopped cannot
 -- invalidate the saved worker cursor, inventory contract, or flight lease.
 assert(not S.active,"Pause and exit the host before registering sources")
 local n=assert(A[2],"Provide a connected inventory");assert(not isVoid(n),"Use void command, never register a Void Chest as a source")
 for _,d in ipairs(S.docks)do assert(d.name~=n,"Already a dock")end
 local items=C.list(n);local size=peripheral.call(n,"size")
 local old=S.sources[n]
 if cmd=="condenser"then
  assert(size==84 or size==91,"Unsupported condenser layout")
  assert(size==84 or(A[3]and A[3]:match("^[%w_:./-]+@%d+$")),"MK1 target required")
  if size==91 then
   assert(items[1]and C.key(items[1])==A[3],"MK1 target must match the template in slot 1")
  end
  assert(not old or old.condenser or not next(S.jobs),"Cannot change a normal source into a condenser during saved jobs")
  S.sources[n]={size=size,condenser=true,target=A[3]}
 else
  assert(not n:find("condenser",1,true)and not(old and old.condenser),"Use condenser command")
  S.sources[n]={size=size}
 end
 save();print("Registered source "..n.."; saved jobs and leases kept");return
end
if cmd=="rollout"then
 assert(not S.active,"Pause the host before enabling a worker rollout")
 assert(A[2]=="on"or A[2]=="off","Use rollout on|off")
 S.rollout=A[2]=="on";save();print(S.rollout and "Rollout enabled; parked idle workers update automatically"or"Rollout disabled");return
end
if cmd=="autoalign"then assert(A[2]=="on"or A[2]=="off");S.autoAlign=A[2]=="on";save();return end
-- Run update service while safely idle. Workers request updates only when parked.
if cmd=="updateworkers"then
 idle();C.modem()
 local w=C.fetch(C.URL.."usb_worker.lua");local c=C.fetch(C.URL.."usb_common.lua")
 assert(load(w,"worker")and load(c,"common")and w:find("Universal Schematic Builder worker",1,true),"Invalid release")
 local pending={};for _,id in ipairs(S.ids)do pending[id]=true end
 local start=os.clock()
 while next(pending)and os.clock()-start<math.max(60,#S.ids*5)do
  local id,m=rednet.receive(C.proto,1)
  if pending[id]and type(m)=="table"then
   if m.kind=="poll"and C.eq(m.pos,S.parks[id])and not m.task then
    rednet.send(id,{kind="reply",req=m.req,status="UPDATE",workerHash=C.hash(w),commonHash=C.hash(c)},C.proto)
   elseif m.kind=="updated"then
    print(id.." "..tostring(m.status));pending[id]=nil
    rednet.send(id,{kind="reply",req=m.req,status="OK"},C.proto)
   end
  end
 end
 for id in pairs(pending)do print(id.." OFFLINE / NOT PARKED")end;return
end
local P=S.project and C.parse(C.bytes(path(S.project)))or nil
if P then assert(P.hash==S.hash,"Project bytes changed; refusing to re-plan")end
local function ignored(k)return S.skipItems and S.skipItems[k]==true end
if cmd=="skip"then
 if not A[2]or A[2]=="status"then
  local any=false;for k in pairs(S.skipItems or {})do print("Ignored: "..k);any=true end
  if not any then print("No ignored items")end;return
 end
 assert(not S.active,"Pause and exit the host first")
 local k=A[2];assert(P and P.counts[k]and k~=C.FUEL,"Use an exact non-fuel item key from this project")
 S.skipItems=S.skipItems or {}
 if not S.skipItems[k]then S.skipItems[k]=true;S.skipVersion=(S.skipVersion or 0)+1;save()end
 print("Ignoring "..k.." ("..P.counts[k].." in original plan); existing placed blocks are untouched.")
 print("Run rollout on, then run. This applies only to the selected project.")
 return
end
local function checkPlacement(p)
 local w,h,l=C.dim(P,p.rot)
 local function outside(q)return q.x<p.x or q.x>=p.x+w or q.z<p.z or q.z>=p.z+l end
 local cruise=p.y+h+2
 for _,q in pairs(S.parks)do assert(outside(q),"A park lies inside future building footprint");cruise=math.max(cruise,q.y+2)end
 for _,d in ipairs(S.docks)do assert(outside(d.pos),"A dock lies inside future building footprint");cruise=math.max(cruise,d.pos.y+2)end
 assert(p.y>=1 and cruise<=255,"Insufficient flight clearance below world height 256")
 return cruise,w,h,l
end
if cmd=="repair"then
 idle();assert(not S.confirmed,"Change repair mode only before confirm")
 local mode=A[2];if not mode then print("Repair mode: "..(S.repairMode and "ON"or "OFF"));return end
 assert(mode=="on"or mode=="off","Use repair on|off")
 if mode=="on"then assert(yes("Allow digging only verified ordinary blocks in planned build columns and repairing openings?"),"Cancelled")end
 local on=mode=="on";if S.place then
  local q={};for k,v in pairs(S.place)do q[k]=v end;q.repair=on
  if P then C.plan(P,q)end;S.place=q
 end
 S.repairMode=on;save();print("Repair mode: "..(on and "ON"or "OFF"));return
end
if cmd=="place"then
 idle();assert(P,"Select project first");assert(not S.confirmed,"Cannot move a confirmed project")
 local p=C.xyz(A[2],A[3],A[4]);p.rot=assert(C.integer(A[5]or 0));p.mirror=A[6]=="mirror";p.repair=S.repairMode or false;assert(p.rot==0 or p.rot==90 or p.rot==180 or p.rot==270)
 checkPlacement(p);S.place=p;save();print("Placement set. Run plan or use preview before confirm.");return
end
-- Explicit source rules: do not touch condenser template slot or fuel/EMC input.
local function sourceSlots(n,rule)
 local result={};if isVoid(n)then return result end
 -- Prevent other dock-filling requests from consuming the return baseline.
 if rule.dock then for i,d in ipairs(S.docks)do if d.name==n then local j=S.jobs[S.leases[i]];if j and j.phase=="RETURN"and j.voidReturn then return result end;break end end end
 local ok,items=pcall(C.list,n);if not ok then return result end
 for slot,it in pairs(items)do
  local key=C.key(it)
  if key and (not rule.condenser or(rule.size==84 and slot>=43 and slot<=84)or(rule.size==91 and slot>=2 and key==rule.target))
   and(not rule.dock or slot>16)then result[#result+1]={name=n,slot=slot,key=key,count=it.count}end
 end
 table.sort(result,function(a,b)return a.slot<b.slot end);return result
end
local function stock()
 local count={}
 for n,r in pairs(S.sources)do for _,s in ipairs(sourceSlots(n,r))do count[s.key]=(count[s.key]or 0)+s.count end end
 for _,d in ipairs(S.docks)do for _,s in ipairs(sourceSlots(d.name,{dock=true}))do count[s.key]=(count[s.key]or 0)+s.count end end
 return count
end
local tasks,windows,cruise
if S.place then cruise=checkPlacement(S.place);tasks,windows=C.plan(P,S.place)end
-- Low routes require an aligned depot: one distinct dock per row, each
-- park aligned with a dock, all columns outside the footprint and probe margin.
local depot
local function configureDepot()
 depot=nil
 if not S.place or not P or #S.docks<1 then return end
 local w,h,l=C.dim(P,S.place.rot);local maxY=0
 local minX,maxX,minZ,maxZ=math.huge,-math.huge,math.huge,-math.huge
 local function include(p)
  minX=math.min(minX,p.x);maxX=math.max(maxX,p.x);minZ=math.min(minZ,p.z);maxZ=math.max(maxZ,p.z);maxY=math.max(maxY,p.y)
 end
 for _,d in ipairs(S.docks)do include(d.pos)end
 for _,p in pairs(S.parks)do include(p)end
 local level=maxY+2
 if not cruise or level>cruise-3 then return end
 for _,axis in ipairs({"z","x"})do
  local cross=axis=="z"and"x"or"z"
  local safe=(axis=="z"and(maxX<S.place.x-1 or minX>=S.place.x+w+1))or(axis=="x"and(maxZ<S.place.z-1 or minZ>=S.place.z+l+1))
  if safe then
   local docks,rows={},{};local valid=true;local dCross=S.docks[1].pos[cross]
   for i,d in ipairs(S.docks)do local r=d.pos[axis];if docks[r]or d.pos[cross]~=dCross then valid=false;break end;docks[r]=i end
   if valid then for _,id in ipairs(S.ids)do local r=S.parks[id][axis];if not docks[r]then valid=false;break end;rows[id]=r end end
   if valid then depot={axis=axis,level=level,docks=docks,rows=rows};return end
  end
 end
end
configureDepot()
if cmd=="plan"or cmd=="confirm"then
 assert(tasks,"Select and place a project first")
 local st=stock();local missing=0;print(P.total.." blocks | "..#tasks.." batches | "..#windows.." work regions")
 for k,q in pairs(P.counts)do if ignored(k)then print(k.." "..q.." IGNORED")else local have=st[k]or 0;print(k.." "..q.." needed / "..have.." available");missing=missing+math.max(0,q-have)end end
 print("Missing now: "..missing.." blocks. Fuel supplied per task.")
 print(depot and ("Short depot flight Y"..depot.level.." | aligned docks "..#S.docks)or "Depot layout not straight/clear: use safe high flight")
 if cmd=="confirm"then
  idle();assert(not S.confirmed,"Already confirmed");assert(yes("Confirm this exact placement? Building starts only after S."),"Cancelled")
  S.confirmed=true;S.window=1;save()
 end
 return
end
assert(cmd=="run","Unknown command; use help")
C.modem()
local seen,replyCache={},{}
local function workerStatus(id,r)
 local age=seen[id]and os.clock()-seen[id]or math.huge
 if age<15 then return tostring(r.status or "READY")end
 if age<45 then return "LINK DELAY"end
 return "OFFLINE"
end
local rolloutFiles,rolloutRetry
if S.rollout then
 local ok,w,c=pcall(function()return C.fetch(C.URL.."usb_worker.lua"),C.fetch(C.URL.."usb_common.lua")end)
 if ok and load(w)and load(c)and w:find("capDepot=1",1,true)and w:find("capRecall=1",1,true)and w:find("capRedirect=1",1,true)and(not S.voidChest or w:find("capVoid=1",1,true))and(not S.groupMode or w:find("capGroup=1",1,true))and w:find("capNav=1",1,true)and w:find("capLoad=1",1,true)and w:find("capRejoin=1",1,true)and w:find("capTier=1",1,true)and(not next(S.skipItems or {})or w:find("capSkip=1",1,true))then
  rolloutFiles={workerHash=C.hash(w),commonHash=C.hash(c)};rolloutRetry={}
 else print("Worker rollout download unavailable; current jobs preserved")end
end
local function reply(id,m,v)v.req=m.req;v.kind="reply";v.active=S.active;v.recall=S.drain==true;v.capRedirect=1;v.capNav=1;v.skipItems=S.skipItems or {};v.skipVersion=S.skipVersion or 0;v.controlEpoch=S.controlEpoch or 0;v.groupCancelled=S.wave and S.wave.cancelled==true or false;v.groupHold=S.wave and not S.wave.cancelled and S.wave.probePending and S.wave.probePending~=id or false;rednet.send(id,v,C.proto)end
local function pushControl()
 -- The normal request/response path remains the fallback if a Turtle is
 -- unloaded or misses the broadcast. The epoch prevents a stale reply
 -- from undoing a newer DEPOT/START control signal.
 if rednet.broadcast then pcall(rednet.broadcast,{kind="control",controlEpoch=S.controlEpoch or 0,recall=S.drain==true,capRedirect=1,capNav=1,groupCancelled=S.wave and S.wave.cancelled==true or false},C.proto)end
end
local function worker(id)return S.parks[id]~=nil end
local function freeDock(id,short)
 if short and depot and depot.rows[id]then
  local i=depot.docks[depot.rows[id]]
  if not S.leases[i]then return i end
  return nil -- Wait for the worker's own row rather than cross other rows.
 end
 for i in ipairs(S.docks)do if not S.leases[i]then return i end end
end
local function stageList(d)
 local l=C.list(d.name);local t={};for i,it in pairs(l)do if i<=16 then t[i]=it end end;return t
end
local function validateStage(d,slots)
 local list=stageList(d);for i,it in pairs(list)do local w=slots[i];assert(w and C.key(it)==w.key and it.count<=w.count,"Unexpected staging contents: "..d.name.." slot "..i)end;return list
end
-- One bounded, verified inventory operation per request. A stalled dock
-- cannot monopolise the host; physical contents remain the checkpoint.
local function archive(d)
 local l=C.list(d.name);local size=peripheral.call(d.name,"size")
 for i=1,16 do
  local it=l[i]
  if it then
   local k=C.key(it);assert(k,"Unsupported NBT item in dock")
   local pos;for j=17,size do local q=l[j];if q and C.key(q)==k and q.count<64 then pos=j;break end end
   if not pos then for j=17,size do if not l[j]then pos=j;break end end end
   assert(pos,"Dock storage full")
   local n=peripheral.call(d.name,"pushItems",d.name,i,it.count,pos);assert(type(n)=="number"and n>0,"Cannot archive dock contents")
   local now=C.list(d.name);assert((now[i]and now[i].count or 0)==it.count-n,"Uncertain archive transfer")
   return not next(stageList(d))
  end
 end
 return true
end
local preferred,scans={},{}
local function fill(d,slots)
 local l=validateStage(d,slots)
 local i,w,have
 for j,entry in ipairs(slots)do
  local n=l[j]and l[j].count or 0
  if n<entry.count then i,w,have=j,entry,n;break end
 end
 if not i then scans[d.name]=nil;return true end
 local scan=scans[d.name]
 if not scan or scan.i~=i or scan.key~=w.key then
  local sources,used={},{}
  local function add(n)
   if not n or used[n]then return end
   local rule=S.sources[n]
   if rule and rule.condenser and rule.target~=w.key then return end
   used[n]=true;sources[#sources+1]=n
  end
  add(preferred[w.key])
  for n,r in pairs(S.sources)do if r.condenser and r.target==w.key then add(n)end end
  add(d.name);for _,other in ipairs(S.docks)do add(other.name)end
  for n in pairs(S.sources)do add(n)end
  scan={i=i,key=w.key,sources=sources,next=1};scans[d.name]=scan
 end
 -- Bound list calls and transfers per request; resume the scan next time.
 local checks=0
 while scan.next<=#scan.sources and checks<4 do
  local n=scan.sources[scan.next];checks=checks+1
  local rule=S.sources[n]or {dock=true}
  for _,entry in ipairs(sourceSlots(n,rule))do
   if entry.key==w.key then
    local q=math.min(w.count-have,entry.count)
    local got=peripheral.call(n,"pushItems",d.name,entry.slot,q,i)
    assert(type(got)=="number"and got>=0 and got<=q,"Uncertain inventory transfer")
    l=validateStage(d,slots);local after=l[i]and l[i].count or 0
    assert(after==have+got,"Transfer verification failed")
    if got>0 then
     preferred[w.key]=n
     if after==w.count then scans[d.name]=nil end
     local all=true
     for j,x in ipairs(slots)do if (l[j]and l[j].count or 0)<x.count then all=false;break end end
     if all then scans[d.name]=nil;return true end
     return false,"Loading slot "..i.."/"..#slots
    end
    -- At most one transfer attempt per request (including a zero transfer).
    scan.next=scan.next+1;return false,"Loading slot "..i.."/"..#slots
   end
  end
  scan.next=scan.next+1
 end
 if scan.next>#scan.sources then scans[d.name]=nil;return false,"Missing "..(w.count-have).." x "..w.key end
 return false,"Searching for "..w.key
end
-- Count all unfinished work, including active/paused/recalled tasks.
-- A type is disposable only once the returning task is its final consumer.
local remaining={}
local function taskMaterials(t)
 local counts={};for k,q in pairs(t.need)do local key=P.palette[k].key;if not ignored(key)then counts[key]=(counts[key]or 0)+q end end;return counts
end
local function launchReady()
 local w=S.wave
 if not w or w.cancelled or w.stage~=0 or not next(w.members)then return false end
 if S.flight or next(S.airFlights or {})or next(S.depotFlights or {})or next(S.localProbes or {})then return false end
 for id in pairs(S.jobs)do if not w.members[id]then return false end end
 for id in pairs(w.members)do if not w.loaded[id]then return false end end
 w.stage=1;return true
end
if tasks then
 local owned={};for _,j in pairs(S.jobs)do owned[j.task]=true end
 local changed=false
 for _,t in ipairs(tasks)do
  if not S.done[t.id]then
   local counts=taskMaterials(t)
   if not next(counts)and next(S.skipItems or {})and not owned[t.id]then
    S.done[t.id]=true;S.skipOnly=S.skipOnly or {};S.skipOnly[t.id]=true;changed=true
   else for k,q in pairs(counts)do remaining[k]=(remaining[k]or 0)+q end end
  end
 end
 if S.wave and S.wave.stage==0 then
  for id,tid in pairs(S.wave.members)do
   if not S.jobs[id]and S.skipOnly and S.skipOnly[tid]then S.wave.members[id]=nil;changed=true end
  end
  if not next(S.wave.members)then S.wave=nil;changed=true
  else
   if launchReady()then changed=true end
  end
 end
 if changed then save()end
end
-- Compute a fresh compact staging manifest from the *actual* worker
-- inventory, preserving stack boundaries and all exact item metadata.
local function pickupDeficit(j,cargo)
 assert(type(cargo)=="table","Missing pickup inventory")
 local need,left={},{}
 for _,w in ipairs(j.slots)do need[w.key]=(need[w.key]or 0)+w.count end
 for k,n in pairs(cargo)do assert(need[k]and C.integer(n)and n>0 and n<=need[k],"Unexpected pickup cargo "..tostring(k));left[k]=n end
 local slots={}
 for _,w in ipairs(j.slots)do local have=math.min(left[w.key]or 0,w.count);left[w.key]=(left[w.key]or 0)-have
  if have<w.count then slots[#slots+1]={key=w.key,count=w.count-have}end
 end
 return slots
end
local function sameSlots(a,b)
 if #a~=#b then return false end
 for i,v in ipairs(a)do if v.key~=b[i].key or v.count~=b[i].count then return false end end
 return true
end
local function filteredManifest(j)
 local slots,amounts={},{};local changed=false
 for _,w in ipairs(j.slots)do if ignored(w.key)then changed=true else slots[#slots+1]=w end end
 for k,q in pairs(j.amounts)do if ignored(k)then changed=true else amounts[k]=q end end
 return slots,amounts,changed
end
local function protected(k)
 return k:match("^minecraft:coal@")or k:match("^minecraft:coal_block@")or k:match("^minecraft:lava_bucket@")or k:match("^minecraft:blaze_rod@")or k:match("^projecte:")
end
local function returnSnapshot(j,d,m)
 if not isVoid(S.voidChest)or m.capVoid~=1 or type(m.cargo)~="table"then return end
 local cargo,total={},0
 for k,q in pairs(m.cargo)do
  if type(k)~="string"or not k:match("^[%w_:./-]+@%d+$")or type(q)~="number"or not C.integer(q)or q<=0 or q>1024 then return end
  total=total+q;if total>1024 then return end
  -- Only planned material types; never discard unknown salvage or fuel.
  if P.counts[k]and not protected(k)then cargo[k]=q end
 end
 if not next(cargo)then return end
 local ok,list=pcall(C.list,d.name);if not ok then return end
 local baseline={};local slots={}
 for i,it in pairs(list)do local k=C.key(it);slots[i]=true
  if k and cargo[k]then baseline[k]=(baseline[k]or 0)+it.count;slots[i]={key=k,count=it.count}end
 end
 j.voidReturn={target=S.voidChest,cargo=cargo,baseline=baseline,slots=slots}
end
-- One bounded transfer per finish request. Pre-reserve the maximum debit
-- before touching the void inventory, so interruption can only keep excess.
local function voidReturned(j)
 local v=j.voidReturn;if not v or not isVoid(v.target)or S.voidChest~=v.target then return false end
 if S.sources[v.target]then return false end
 for _,d in ipairs(S.docks)do if d.name==v.target then return false end end
 local name=S.docks[j.dock].name
 local list=C.list(name);local totals={};local current=taskMaterials(tasks[j.task])
 for _,it in pairs(list)do local k=C.key(it);if k and v.cargo[k]then totals[k]=(totals[k]or 0)+it.count end end
 for i,it in pairs(list)do
  local k=C.key(it);local old=v.slots[i]
  if k and (v.cargo[k]or 0)>0 and not protected(k)and P.counts[k]and (remaining[k]or 0)<=(current[k]or 0)and (not old or type(old)=="table"and old.key==k)then
   local q=math.min(v.cargo[k],it.count-(old and old.count or 0),(totals[k]or 0)-(v.baseline[k]or 0))
   if q>0 then
    v.cargo[k]=v.cargo[k]-q;save()
    local got=peripheral.call(name,"pushItems",v.target,i,q)
    assert(type(got)=="number"and got>=0 and got<=q,"Uncertain void transfer")
    local after=C.list(name)[i];assert((not after or C.key(after)==k)and (after and after.count or 0)==it.count-got,"Uncertain void source change")
    if got>0 then print("Voided return: "..got.." x "..k)end
    return got>0
   end
  end
 end
 return false
end
local function doneCount()
 local n=0;if tasks then for i in pairs(S.done)do n=n+#tasks[i].points end end;return n
end
local function finishRecall()
 if not S.drain then return end
 for _,j in pairs(S.jobs)do if not j.recalled then return end end
 S.active=false;S.drain=nil;save()
end
local function advanceWindow()
 if not tasks or not S.confirmed then return end
 while S.window and S.window<=#windows do
  local win=windows[S.window];local pending=false
  for _,t in ipairs(tasks)do if t.window==win and not S.done[t.id]then pending=true;break end end
  if pending then return end
  S.window=S.window+1
  if S.window<=#windows and not S.autoAlign then S.active=false end
  save()
 end
 if not S.finished then S.finished=true;S.active=false;save()end
end
-- Group waves reserve disjoint tasks before loading, not loading docks.
-- Every member returns to its own park loaded, freeing its dock for the next
-- member. A whole convoy moves in the same direction on one axis at a time;
-- the host advances only once every member is at the exact leg destination.
local function waveAll(t)
 for id in pairs(S.wave.members)do if not t[id]then return false end end;return true
end
-- Rows rise directly to their convoy height. Rank by the first nonzero
-- travel axis, from the leading edge backwards. Preserve all heights in
-- the durable wave; old in-flight waves retain their original flat layout.
local function setTierLevels(w)
 local function ranks(axis,sign)
  local values,seen={},{}
  for id in pairs(w.members)do local v=S.parks[id][axis];if not seen[v]then seen[v]=true;values[#values+1]=v end end
  table.sort(values,function(a,b)return sign*a>sign*b end)
  if w.level+#values-1>255 then return nil end
  local map={};for i,v in ipairs(values)do map[v]=i-1 end
  local levels={};for id in pairs(w.members)do levels[id]=w.level+map[S.parks[id][axis]]end
  return levels
 end
 local ax=w.dx~=0 and "x"or"z";local rx=w.dz~=0 and "z"or"x"
 local d=ax=="x"and w.dx or w.dz;local rd=rx=="x"and w.dx or w.dz
 w.outLevels=ranks(ax,d<0 and -1 or 1)
 w.backLevels=ranks(rx,rd>0 and -1 or 1)
 if not w.outLevels or not w.backLevels then w.outLevels=nil;w.backLevels=nil end
end
local function newWave()
 if not S.groupMode or S.wave or next(S.jobs)or not tasks or cruise>=255 then return end
 for _,id in ipairs(S.ids)do
  local r=S.reports[id];if not S.ready[id]or not r or r.capGroup~=1 or r.capLoad~=1 or r.capRejoin~=1 or r.capTier~=1 or(next(S.skipItems or {})and r.capSkip~=1)or not seen[id]or os.clock()-seen[id]>15 then return end
 end
 local members,strips={},{};local i=1;local sx,sz,px,pz=0,0,0,0
 local minx,maxx,minz,maxz=math.huge,-math.huge,math.huge,-math.huge
 for _,t in ipairs(tasks)do
  if t.window==windows[S.window]and not S.done[t.id]and not strips[t.strip]then
   local id=S.ids[i];if not id then break end
   members[id]=t.id;strips[t.strip]=true
   sx=sx+t.points[1].x;sz=sz+t.points[1].z;px=px+S.parks[id].x;pz=pz+S.parks[id].z;i=i+1
   local p=S.parks[id];minx=math.min(minx,p.x);maxx=math.max(maxx,p.x);minz=math.min(minz,p.z);maxz=math.max(maxz,p.z)
  end
 end
 if i==1 then return end
 local wx,wz=windows[S.window]:match("^(-?%d+):(-?%d+)$");wx,wz=tonumber(wx)*80,tonumber(wz)*80
 assert(maxx-minx<80 and maxz-minz<80,"Group parking footprint must fit in a 5x5 chunk region")
 local dx=math.max(wx-minx,math.min(wx+79-maxx,math.floor((sx-px)/(i-1)+.5)))
 local dz=math.max(wz-minz,math.min(wz+79-maxz,math.floor((sz-pz)/(i-1)+.5)))
 S.wave={members=members,stage=0,arrivals={},loaded={},departed={},workdone={},backReady={},dx=dx,dz=dz,level=cruise+1};setTierLevels(S.wave)
 save()
end
local function resumePoint(j)
 return tasks[j.task].points[(j.resumeCursor or 0)+1] or tasks[j.task].points[1]
end
local function regroupParked()
 if not S.groupMode or not next(S.jobs)or S.wave and not S.wave.cancelled then return true end
 if cruise>=255 or not tasks then return false,"No safe group cruise"end
 if S.flight or next(S.airFlights or {})or next(S.depotFlights or {})or next(S.localProbes or {})or(S.wave and (S.wave.probe or next(S.wave.spread or {})))then return false,"Wait for all DEPOT flights to finish"end
 local members,strips,updates={}, {}, {}
 local wx,wz=windows[S.window]:match("^(-?%d+):(-?%d+)$");wx,wz=tonumber(wx)*80,tonumber(wz)*80
 -- Validate every saved job before changing any one of them.
 for id,j in pairs(S.jobs)do
  local r=S.reports[id];local t=tasks[j.task]
  if not j.recalled or not r or not C.eq(r.pos,S.parks[id])or r.capRejoin~=1 or r.capTier~=1 then return false,"DEPOT first; wait for worker "..id end
  local cursor=C.integer(r.cursor)
  if not t or t.window~=windows[S.window]or not cursor or cursor<0 or cursor>#t.points or strips[t.strip]then return false,"Saved task validation failed for "..id end
  strips[t.strip]=true
  local mode
  if cursor==#t.points then
   if j.phase~="BUILD"and j.phase~="RETURN"then return false,"Unexpected finished task phase"end
   mode="cleanup"
  elseif j.phase=="PREP"or j.phase=="FILL"or j.phase=="READY"then
   if cursor~=0 or not j.dock or S.leases[j.dock]~=id then return false,"Invalid saved loading lease"end
   mode="load";members[id]=j.task
  elseif j.phase=="LOADED"or j.phase=="ASSEMBLED"or j.phase=="BUILD"then
   if j.phase=="LOADED"and(not j.dock or S.leases[j.dock]~=id)then return false,"Invalid saved cargo lease"end
   mode="carry";members[id]=j.task
  else return false,"Unsupported saved phase "..tostring(j.phase)end
  updates[id]={mode=mode,cursor=cursor}
 end
 -- Refill the wave with idle workers and unfinished, non-overlapping strips.
 local idle={};for _,id in ipairs(S.ids)do if not S.jobs[id]then idle[#idle+1]=id end end
 local ii=1
 for _,t in ipairs(tasks)do
  if not idle[ii]then break end
  if t.window==windows[S.window]and not S.done[t.id]and not strips[t.strip]then
   members[idle[ii]]=t.id;strips[t.strip]=true;ii=ii+1
  end
 end
 local sx,sz,px,pz,n=0,0,0,0,0
 local minx,maxx,minz,maxz=math.huge,-math.huge,math.huge,-math.huge
 for id,tid in pairs(members)do local park=S.parks[id];local c=updates[id]and updates[id].cursor or 0;local b=tasks[tid].points[c+1]
  sx=sx+b.x;sz=sz+b.z;px=px+park.x;pz=pz+park.z;n=n+1
  minx=math.min(minx,park.x);maxx=math.max(maxx,park.x);minz=math.min(minz,park.z);maxz=math.max(maxz,park.z)
 end
 if n>0 then
  if maxx-minx>=80 or maxz-minz>=80 then return false,"Parking footprint exceeds region"end
  local dx=math.max(wx-minx,math.min(wx+79-maxx,math.floor((sx-px)/n+.5)))
  local dz=math.max(wz-minz,math.min(wz+79-maxz,math.floor((sz-pz)/n+.5)))
  S.wave={members=members,stage=0,arrivals={},loaded={},departed={},workdone={},backReady={},dx=dx,dz=dz,level=cruise+1};setTierLevels(S.wave)
 else S.wave=nil end
 for id,u in pairs(updates)do
  local j=S.jobs[id];j.regroup=u.mode;j.resumeCursor=u.cursor;j.group=u.mode~="cleanup"
  if u.mode=="carry"and j.phase=="BUILD"then j.phase="ASSEMBLED"end
 end
 return true
end
local function groupInfo(id)
 local w=assert(S.wave)
 return {dx=w.dx,dz=w.dz,level=w.outLevels and w.outLevels[id]or w.level,backLevel=w.backLevels and w.backLevels[id]or w.level,tiered=w.outLevels~=nil}
end
local function groupTarget(id,leg)
 local p=S.parks[id];local w=groupInfo(id)
 local height=leg>=6 and w.backLevel or w.level
 if leg==1 or leg==8 then return C.xyz(p.x,height,p.z)
 elseif leg==2 or leg==7 then return C.xyz(p.x+w.dx,height,p.z)
 elseif leg==3 or leg==6 then return C.xyz(p.x+w.dx,height,p.z+w.dz)
 elseif leg==9 then return p end
 error("Invalid convoy leg")
end
-- Spread/assembly flights reserve their three-dimensional swept routes.
local function spreadPending()return S.wave and next(S.wave.spread or {})~=nil end
-- Keep the original persisted single lease as the first reservation, so an
-- update on a paused host does not revoke a worker already in the air.
local function airList()
 local t={};if S.flight then t[#t+1]=S.flight end
 for _,f in pairs(S.airFlights or {})do t[#t+1]=f end;return t
end
local function airFor(id)
 if S.flight and S.flight.id==id then return S.flight end
 return (S.airFlights or {})[id]
end
local function airSet(id,f)
 if S.flight and S.flight.id==id or not S.flight and not (S.airFlights or {})[id]then S.flight=f
 else S.airFlights=S.airFlights or {};S.airFlights[id]=f end
end
local function airClear(id)
 if S.flight and S.flight.id==id then
  S.flight=nil;local k,v=next(S.airFlights or {});if k then S.flight=v;S.airFlights[k]=nil end
 elseif S.airFlights then S.airFlights[id]=nil end
end
local function anyAir()return S.flight~=nil or next(S.airFlights or {})~=nil end
-- Horizontal reservations include the one-block heading probe margin. The
-- ascent/descent columns use their actual elevations; low parked Turtles
-- cannot unnecessarily block a cruise-height flight over the same X/Z.
local function airBoxes(f)
 local a,b=f.from,f.target;if not a or not b then return nil end
 if f.waiting then return {{a.x,a.x,a.y,a.y,a.z,a.z}}end
 local cruise=f.level or cruise
 return {
  {a.x,a.x,math.min(a.y,cruise),math.max(a.y,cruise),a.z,a.z},
  {math.min(a.x,b.x)-1,math.max(a.x,b.x)+1,cruise,cruise,a.z-1,a.z+1},
  {b.x-1,b.x+1,cruise,cruise,math.min(a.z,b.z)-1,math.max(a.z,b.z)+1},
  {b.x,b.x,math.min(b.y,cruise),math.max(b.y,cruise),b.z,b.z}
 }
end
local function airOverlap(a,b)
 local aa,bb=airBoxes(a),airBoxes(b);if not aa or not bb then return true end
 for _,x in ipairs(aa)do for _,y in ipairs(bb)do
  if x[1]<=y[2]and y[1]<=x[2]and x[3]<=y[4]and y[3]<=x[4]and x[5]<=y[6]and y[5]<=x[6]then return true end
 end end;return false
end
local function probeAirConflict(probe,f)
 local boxes=airBoxes(f);if not boxes then return true end
 local p=probe.pos
 for _,b in ipairs(boxes)do
  if p.x-1<=b[2]and b[1]<=p.x+1 and p.y>=b[3]and p.y<=b[4]and p.z-1<=b[6]and b[5]<=p.z+1 then return true end
 end;return false
end
local function airConflict(candidate,id)
 for _,f in ipairs(airList())do if f.id~=id and airOverlap(candidate,f)then return true end end
 for wid,p in pairs(S.localProbes or {})do if wid~=id and probeAirConflict(p,candidate)then return true end end
 return false
end
local function ownsStrip(j,p)
 local b=tasks[j.task].points[1]
 return p and C.integer(p.x)and C.integer(p.y)and C.integer(p.z)and p.x==b.x and math.floor(p.z/16)==math.floor(b.z/16)and p.y>=1 and p.y<=cruise-1
end
local function allocate(id,m)
 if not S.active or not tasks or S.drain then return nil end
 if m.capLoad~=1 or m.capRejoin~=1 or m.capTier~=1 or next(S.skipItems or {})and m.capSkip~=1 then return nil end
 assert(not S.place.repair or m.capRepair==1,"Update worker for repair mode")
 assert(P.version~="USB2"or m.capPlan==2,"Update worker for extended block plan")
 advanceWindow();if S.finished or not S.active then return nil end
 local win=windows[S.window];local busy={};for _,j in pairs(S.jobs)do busy[tasks[j.task].strip]=true end
 if S.groupMode and not S.wave then
  -- Safely drain earlier independent jobs before beginning the first wave.
  if next(S.jobs)then return nil end
  assert(cruise<255,"Group mode needs one extra air block above the normal cruise plane")
  newWave();if not S.wave then return nil end
 end
 if S.wave and (S.wave.cancelled or not S.wave.members[id]or S.wave.stage~=0 or m.capGroup~=1)then return nil end
 local short=depot and m.capDepot==1
 local d=freeDock(id,short);if not d then return nil end
 local task
 if S.wave then task=tasks[S.wave.members[id]]
 else for _,t in ipairs(tasks)do if t.window==win and not S.done[t.id]and not busy[t.strip]then task=t;break end end end
 if not task then return nil end
 local budget=C.budget(task,S.parks[id],S.docks[d].pos,cruise)
 local extra=0;local origin=S.docks[d].pos
 for _,other in ipairs(S.docks)do local q=other.pos;extra=math.max(extra,2*(math.abs(q.x-origin.x)+math.abs(q.y-origin.y)+math.abs(q.z-origin.z)))end
 budget=budget+extra
 if S.wave then
  local p=S.parks[id];local t=groupTarget(id,3);local b,e=task.points[1],task.points[#task.points]
  -- Include the extra park/staging legs and both complete convoy translations.
  budget=budget+2*((S.wave.outLevels and S.wave.outLevels[id]or S.wave.level)-cruise)+2*((S.wave.backLevels and S.wave.backLevels[id]or S.wave.level)-cruise)+2*(cruise-p.y)+2*(math.abs(S.wave.dx)+math.abs(S.wave.dz))+math.abs(t.x-b.x)+math.abs(t.z-b.z)+math.abs(t.x-e.x)+math.abs(t.z-e.z)+80
 end
 if m.capRecall==1 then
  local p=S.parks[id];local far=0
  for _,b in ipairs(task.points)do far=math.max(far,2*cruise-p.y-b.y+math.abs(p.x-b.x)+math.abs(p.z-b.z))end
  budget=budget+2*far+40
 end
 local fuel=m.fuel=="unlimited"and budget or tonumber(m.fuel)or 0
 local fuelMax=m.limit=="unlimited"and math.huge or tonumber(m.limit)or 0
 assert(fuelMax>=budget,"Not enough fuel capacity for this task")
 local blocks=math.ceil(math.max(0,budget-fuel)/800)
 local slots,amounts=C.manifest(task,P,blocks)
 local j={task=task.id,dock=d,phase="PREP",slots=slots,amounts=amounts,fuelBlocks=blocks,budget=budget,depotCruise=short and depot.level or nil,group=S.wave~=nil}
 j.slots,j.amounts=filteredManifest(j);j.skipVersion=S.skipVersion or 0
 S.jobs[id]=j;S.leases[d]=id;if S.reports[id]then S.reports[id].cursor=0 end;save();return j
end
local function jobReply(id,j)
 local task=tasks[j.task]
 local palette={};for k in pairs(task.need)do palette[k]=P.palette[k]end
 return {status="JOB",task=task.id,points=task.points,palette=palette,slots=j.slots,amounts=j.amounts,dock=j.dock,dockPos=S.docks[j.dock].pos,park=nil,cruise=cruise,depotCruise=j.depotCruise,budget=j.budget,phase=j.phase,repair=S.place.repair or false,group=j.group and groupInfo(id)or nil}
end
local function allowedFlight(id,j,p)
 if not p or not C.integer(p.x)or not C.integer(p.y)or not C.integer(p.z)then return false end
 if C.eq(p,S.parks[id])then return true end
 if j.group and S.wave and not S.wave.cancelled and S.wave.stage>=6 and C.eq(p,groupTarget(id,6))then return true end
 if j.dock and C.eq(p,S.docks[j.dock].pos)then return true end
 if p.y~=cruise-1 then return false end
 for _,b in ipairs(tasks[j.task].points)do if b.x==p.x and b.z==p.z then return true end end
 return false
end
-- Exclusive row leases live in the checksummed checkpoint. Neighbor rows
-- are reserved during local travel, because any reboot can require a heading probe.
local function localConflicts(row,except)
 for id,f in pairs(S.depotFlights or {})do if id~=except and math.abs(f.row-row)<=1 then return true end end
 return false
end
local function globalConflicts(row,f)
 if not f then return false end
 if not depot or not f.from or not f.target then return true end
 local axis=depot.axis
 return math.abs(f.from[axis]-row)<=1 or math.abs(f.target[axis]-row)<=1
end
local function requestDepot(id,j,m)
 assert(depot and j.depotCruise==depot.level,"Short depot route unavailable for this job")
 assert(m.target and m.pos and C.integer(m.nonce),"Invalid depot flight")
 local row=depot.rows[id];assert(row and j.dock and depot.docks[row]==j.dock and S.leases[j.dock]==id,"Wrong depot row or missing dock lease")
 local d=S.docks[j.dock].pos;local p=S.parks[id]
 local from,target
 local f=(S.depotFlights or {})[id]
 if j.phase=="RETURN"and C.eq(m.target,d)then from,target=p,d
 elseif j.phase=="RETURN"or ((j.phase=="READY"or j.phase=="LOADED")and C.eq(m.target,p)and (S.drain or f or j.group))then from,target=d,p
 elseif j.phase=="READY"then from,target=p,d else error("Depot flight unavailable in phase "..j.phase)end
 assert(C.eq(m.target,target),"Wrong local destination")
 S.depotFlights=S.depotFlights or {}
 if f then
  assert(f.nonce==m.nonce and C.eq(f.target,target),"Interrupted local flight differs")
  reply(id,m,{status="OK"});return
 end
 assert(C.eq(m.pos,from),"Local flight must begin at reserved park/dock")
 local conflict=airFor(id)~=nil or localConflicts(row,id)
 for _,f in ipairs(airList())do if globalConflicts(row,f)then conflict=true;break end end
 if conflict then
  reply(id,m,{status="WAIT",detail="Depot row reserved"});return
 end
 S.depotFlights[id]={id=id,nonce=m.nonce,row=row,from=from,target=target,level=depot.level};save();reply(id,m,{status="OK"})
end
local function view(m)
 if not P or not S.place then return {status="WAIT",detail="Select and place a project"}end
 local boxes={};local near=m.pos
 if type(near)~="table"or not tonumber(near.x)or not tonumber(near.y)or not tonumber(near.z)then return {status="ERROR",detail="GPS needed"}end
 for _,r in ipairs(P.runs)do
  local x,y,z=C.transform(P,S.place,r.x,r.y,r.z);local xx,yy,zz=C.transform(P,S.place,r.x+r.n-1,r.y,r.z)
  x,z,xx,zz=math.min(x,xx),math.min(z,zz),math.max(x,xx),math.max(z,zz)
  if math.abs(x-near.x)<24 and math.abs(y-near.y)<24 and math.abs(z-near.z)<24 then
   boxes[#boxes+1]={x=x,y=y,z=z,w=xx-x+1,h=1,d=zz-z+1};if #boxes>=192 then break end
  end
 end
 local w,h,l=C.dim(P,S.place.rot);return {status="VIEW",place=S.place,w=w,h=h,l=l,boxes=boxes,project=S.project,total=P.total}
end
local remoteRequest
local function handle(id,m)
 if type(m)~="table"or not m.req then return end
 if id==S.preview and m.kind=="view"then reply(id,m,view(m));return end
 if id==S.remoteID and (m.kind=="remote_view"or m.kind=="remote_cmd")then remoteRequest(id,m);return end
 if not worker(id)then return end
 seen[id]=os.clock()
 if m.pos then S.reports[id]={pos=m.pos,status=m.status or m.kind,fuel=m.fuel,cursor=m.cursor,capRepair=m.capRepair,capPlan=m.capPlan,capDepot=m.capDepot,capRecall=m.capRecall,capRedirect=m.capRedirect,capVoid=m.capVoid,capGroup=m.capGroup,capNav=m.capNav,capSkip=m.capSkip,capLoad=m.capLoad,capRejoin=m.capRejoin,capTier=m.capTier}end
 if m.kind=="register"then
  assert(not S.jobs[id],"Worker has saved active job; preserve its state")
  if S.autoPark and not S.ready[id] and not S.active and not C.eq(m.pos,S.parks[id])then
   local other
   for _,candidate in ipairs(S.ids)do if C.eq(m.pos,S.parks[candidate])then other=candidate;break end end
   assert(other and not S.ready[other]and not S.jobs[other],"Park position outside reserved rectangle or already registered")
   S.parks[id],S.parks[other]=S.parks[other],S.parks[id]
  end
  assert(C.eq(m.pos,S.parks[id]),"Go to assigned park "..C.pos(S.parks[id]))
  S.ready[id]=true;save();reply(id,m,{status="OK",park=S.parks[id]});return
 end
 assert(S.ready[id],"Worker not registered")
 local j=S.jobs[id]
 if m.kind=="updated"and S.rollout then
  if rolloutRetry then rolloutRetry[id]=os.clock()+15 end
  print("Worker "..id.." update: "..tostring(m.status));reply(id,m,{status="OK"});return
 end
 if m.kind=="poll"then
  if rolloutFiles and C.eq(m.pos,S.parks[id])and (not j and not m.task or j and j.recalled and m.task==j.task and m.capNav==1)and (m.capDepot~=1 or m.capRecall~=1 or m.capRedirect~=1 or(S.voidChest and m.capVoid~=1)or(S.groupMode and m.capGroup~=1)or m.capNav~=1 or m.capLoad~=1 or m.capRejoin~=1 or m.capTier~=1 or(next(S.skipItems or {})and m.capSkip~=1))then
   if not rolloutRetry[id]or os.clock()>=rolloutRetry[id]then
    rolloutRetry[id]=os.clock()+10
    reply(id,m,{status="UPDATE",workerHash=rolloutFiles.workerHash,commonHash=rolloutFiles.commonHash})
   else reply(id,m,{status="WAIT",detail="Worker update pending"})end
   return
  end
  if rolloutFiles then
   local all=true
   for _,wid in ipairs(S.ids)do local r=S.reports[wid];if not seen[wid]or os.clock()-seen[wid]>15 or not r or r.capDepot~=1 or r.capRecall~=1 or r.capRedirect~=1 or(S.voidChest and r.capVoid~=1)or(S.groupMode and r.capGroup~=1)or r.capNav~=1 or r.capLoad~=1 or r.capRejoin~=1 or r.capTier~=1 or(next(S.skipItems or {})and r.capSkip~=1)then all=false;break end end
   if all then S.rollout=false;rolloutFiles=nil;save();print("All workers updated")end
  end
  if not S.active then reply(id,m,{status="PAUSE"});return end
  if j then
   if m.task and m.task~=j.task then reply(id,m,{status="ERROR",detail="Task mismatch"});return end
   if not m.task then reply(id,m,jobReply(id,j))
    elseif j.regroup then
     local g=j.group and S.wave and groupInfo(id)or nil
     reply(id,m,{status="GO",regroup={task=j.task,mode=j.regroup,cursor=j.resumeCursor,group=g}})
    else reply(id,m,{status="GO"})end
  elseif m.task then
   if S.lastDone and S.lastDone[id]==m.task then reply(id,m,{status="FINISHED"})else reply(id,m,{status="ERROR",detail="No matching host task"})end
  else
   assert(C.eq(m.pos,S.parks[id]),"Not at assigned park")
   local v=allocate(id,m);reply(id,m,v and jobReply(id,v)or{status="WAIT"})
  end
  return
 end
 assert(j and m.task==j.task,"No matching active task")
 if m.kind=="recall_parked"then
  assert(m.capRecall==1 and C.eq(m.pos,S.parks[id]),"Recall requires exact assigned park")
  assert(not airFor(id)and not (S.depotFlights or {})[id]and not (S.wave and (S.wave.spread or {})[id])and not (S.localProbes or {})[id],"Recall flight still reserved")
  assert(C.integer(m.cursor)and m.cursor>=0 and m.cursor<=#tasks[j.task].points,"Invalid recall cursor")
  -- Idempotent after a lost final ACK. No task cursor, stock, or lease is discarded.
  if S.drain then j.recalled=true;save();finishRecall()end
  reply(id,m,{status="OK"});return
 end
 if m.kind=="finish"and S.done[j.task]then reply(id,m,{status="OK"});return end
 if not S.active then reply(id,m,{status="PAUSE"});return end
 if m.kind=="group_assembled"then
  assert(j.group and S.wave and (j.phase=="LOADED"or j.phase=="ASSEMBLED")and C.eq(m.pos,S.parks[id]),"Loaded worker must be at its assigned park")
  if j.phase=="LOADED"then assert(S.leases[j.dock]==id,"Lost loading lease");S.leases[j.dock]=nil;j.dock=nil;j.phase="ASSEMBLED" end
  if not S.wave.loaded[id]then S.wave.loaded[id]=true;launchReady();save()
  elseif launchReady()then save()end
  reply(id,m,{status="OK"});return
 elseif m.kind=="group_probe_done"then
  assert(j.group and S.wave,"Not a group worker")
  if S.wave.probe==id then
   assert(m.pos and m.pos.y==groupTarget(id,m.leg or (S.wave.stage>=7 and 7 or 2)).y,"Group probe must return to convoy altitude")
   S.wave.probe=nil;S.wave.probePending=nil;S.wave.holds=nil;save()
  elseif S.wave.probePending==id and not S.wave.probe then S.wave.probePending=nil;S.wave.holds=nil;save()end
  reply(id,m,{status="OK"});return
 elseif m.kind=="group_gate"or m.kind=="group_arrive"or m.kind=="group_hold"or m.kind=="group_probe"or m.kind=="group_workdone"or m.kind=="group_back_ready"then
  local w=assert(S.wave,"No active group");assert(j.group and w.members[id]==j.task,"Not a group member")
  if launchReady()then save()end
  if w.cancelled then reply(id,m,{status="OK"});return end
  local leg=C.integer(m.leg)
  local function held()
   if w.probePending and w.probePending~=id then w.holds=w.holds or {};if not w.holds[id]then w.holds[id]=true;save()end;return true end
   return false
  end
  if m.kind=="group_hold"then held();reply(id,m,{status="GO"});return
  elseif m.kind=="group_gate"then
   if held()then reply(id,m,{status="WAIT",detail="Group holds for GPS recovery"});return end
   assert(leg and leg>=1 and leg<=10,"Invalid group gate")
   reply(id,m,w.stage>=leg and {status="GO"}or {status="WAIT",detail="Waiting for group stage "..leg});return
  elseif m.kind=="group_arrive"then
   assert(leg and (leg>=1 and leg<=3 or leg>=7 and leg<=9)and C.eq(m.pos,groupTarget(id,leg)),"Incorrect convoy position")
   held();if w.stage<=leg then
    assert(w.stage==leg,"Convoy leg not released")
    if not w.arrivals[id]then w.arrivals[id]=true
     if waveAll(w.arrivals)then w.stage=leg+1;w.arrivals={}end;save()
    end
   end
   reply(id,m,{status="OK"});return
  elseif m.kind=="group_probe"then
   assert(leg and (leg==2 or leg==3 or leg==7 or leg==8)and w.stage==leg,"Probe outside horizontal leg")
   if not w.probePending then w.probePending=id;w.holds={};save()end
   if w.probePending~=id then held();reply(id,m,{status="WAIT",detail="Group GPS probe reserved"});return end
   for other in pairs(w.members)do if other~=id and not w.holds[other]then reply(id,m,{status="WAIT",detail="Waiting for convoy to hold for GPS"});return end end
   if w.probe~=id then w.probe=id;save()end;reply(id,m,{status="OK"});return
  elseif m.kind=="group_workdone"then
   assert(j.phase=="BUILD"and m.cursor==#tasks[j.task].points,"Work incomplete")
   if not w.workdone[id]then w.workdone[id]=true;if w.stage==5 and waveAll(w.workdone)then w.stage=6 end;save()end
   reply(id,m,w.stage>=6 and {status="GO"}or{status="WAIT",detail="Waiting for all builders"});return
  elseif m.kind=="group_back_ready"then
   assert(j.phase=="BUILD"and m.cursor==#tasks[j.task].points and C.eq(m.pos,groupTarget(id,6)),"Not at return formation")
   if not w.backReady[id]then w.backReady[id]=true;if w.stage==6 and waveAll(w.backReady)then w.stage=7 end;save()end
   reply(id,m,w.stage>=7 and {status="GO"}or{status="WAIT",detail="Assembling return formation"});return
  end
 elseif m.kind=="nav_probe"then
  assert(m.capNav==1 and C.integer(m.nonce)and ownsStrip(j,m.origin),"Invalid local GPS probe origin")
  S.localProbes=S.localProbes or {}
  local old=S.localProbes[id]
  if old then
   assert(old.nonce==m.nonce and C.eq(old.pos,m.origin),"Local GPS probe journal changed")
   reply(id,m,{status="OK"});return
  end
  assert(C.eq(m.pos,m.origin)and not airFor(id)and not (S.depotFlights or {})[id]and not (S.wave and (S.wave.spread or {})[id]),"Local GPS probe must start within owned strip")
  local probe={pos=m.origin,nonce=m.nonce}
  for _,other in pairs(S.localProbes)do
   if other.pos.y==probe.pos.y and math.abs(other.pos.x-probe.pos.x)+math.abs(other.pos.z-probe.pos.z)<=2 then reply(id,m,{status="WAIT",detail="Nearby GPS calibration"});return end
  end
  for _,f in ipairs(airList())do if probeAirConflict(probe,f)then reply(id,m,{status="WAIT",detail="GPS probe near flight corridor"});return end end
  for _,f in pairs(S.wave and S.wave.spread or {})do if probeAirConflict(probe,f)then reply(id,m,{status="WAIT",detail="GPS probe near group approach"});return end end
  S.localProbes[id]=probe;save();reply(id,m,{status="OK"});return
 elseif m.kind=="nav_probe_done"then
  S.lastNavProbe=S.lastNavProbe or {}
  if S.lastNavProbe[id]==m.nonce then reply(id,m,{status="OK"});return end
  local p=assert((S.localProbes or {})[id],"No local GPS probe reserved")
  assert(p.nonce==m.nonce and C.eq(m.pos,p.pos),"Local GPS probe did not return to exact origin")
  S.localProbes[id]=nil;S.lastNavProbe[id]=m.nonce;save();reply(id,m,{status="OK"});return
 elseif m.kind=="stage"then
  if S.drain and m.capRecall==1 and C.eq(m.pos,S.parks[id])then reply(id,m,{status="WAIT",detail="Recall to park"});return end
  assert(j.phase=="PREP"or j.phase=="FILL"or j.phase=="READY","Wrong loading stage")
  local d=S.docks[j.dock]
  assert(S.leases[j.dock]==id,"Dock not owned")
  if m.capRoute==1 and m.routeRepair and not j.depotCruise and depot then
   assert(C.eq(m.pos,S.parks[id])and m.cursor==0,"Legacy route repair requires own park before loading")
   assert(not airFor(id)and not (S.depotFlights or {})[id]and not (S.localProbes or {})[id]and not (S.wave and (S.wave.spread or {})[id]),"Flight still reserved")
   local wanted=assert(depot.docks[depot.rows[id]],"Missing depot row")
   if wanted~=j.dock then
    if S.leases[wanted] then reply(id,m,{status="WAIT",detail="Waiting for own depot row"});return end
    if not archive(d)then reply(id,m,{status="WAIT",detail="Returning legacy staged cargo"});return end
    scans[d.name]=nil;S.leases[j.dock]=nil;S.leases[wanted]=id;j.dock=wanted;d=S.docks[wanted];j.phase="PREP"
   end
   j.depotCruise=depot.level;save()
  end
  if j.repackOnStage then
   assert(C.eq(m.pos,S.parks[id]),"Restage after pickup recall requires own park")
   j.repackOnStage=nil;j.phase="PREP";scans[d.name]=nil;save()
  end
  local slots,amounts,changed=filteredManifest(j)
  if changed then
   if m.capSkip~=1 then reply(id,m,{status="WAIT",detail="Update worker for ignored material"});return end
   assert(C.eq(m.pos,S.parks[id]),"Return to own park before changing a staged manifest")
   j.slots=slots;j.amounts=amounts;j.skipVersion=S.skipVersion or 0;j.phase="PREP";scans[d.name]=nil;save()
  end
  if not next(taskMaterials(tasks[j.task]))and next(S.skipItems or {})and m.capSkip==1 and C.eq(m.pos,S.parks[id])then
   if not archive(d)then reply(id,m,{status="WAIT",detail="Returning unused staged cargo"});return end
   S.leases[j.dock]=nil;S.jobs[id]=nil;S.done[j.task]=true;S.skipOnly=S.skipOnly or {};S.skipOnly[j.task]=true;S.lastDone=S.lastDone or {};S.lastDone[id]=j.task
   if S.wave and j.group then
    S.wave.members[id]=nil;S.wave.loaded[id]=nil
    if not next(S.wave.members)then S.wave=nil
    else launchReady()end
   end
   save();finishRecall();advanceWindow();reply(id,m,{status="FINISHED"});return
  end
  if j.phase=="PREP"then if not archive(d)then reply(id,m,{status="WAIT",detail="Preparing dock"});return end;j.phase="FILL";scans[d.name]=nil;save()end
  if j.phase=="FILL"then
   local ok,why=fill(d,j.slots)
   if not ok then reply(id,m,{status="WAIT",detail=why});return end
   j.phase="READY";save()
  end
  reply(id,m,{status="OK",slots=j.slots,amounts=j.amounts,dock=j.dock,dockPos=d.pos,depotCruise=j.depotCruise});return
 elseif m.kind=="pickup_abort"then
  assert(m.capLoad==1 and j.phase=="READY"and m.cursor==0 and type(m.cargo)=="table"and not next(m.cargo),"Pickup recall requires empty cargo")
  local d=S.docks[j.dock];assert(S.leases[j.dock]==id and C.eq(m.pos,d.pos),"Pickup recall requires leased dock")
  j.repackOnStage=true;j.pickupRepair=nil;scans[d.name]=nil;save();reply(id,m,{status="OK"});return
 elseif m.kind=="pickup_reconcile"then
  assert(m.capLoad==1 and j.phase=="READY"and m.cursor==0 and C.integer(m.nonce)and m.nonce>0,"Invalid pickup repair")
  local d=S.docks[j.dock];assert(S.leases[j.dock]==id and C.eq(m.pos,d.pos),"Pickup repair requires leased dock")
  assert(not airFor(id)and not (S.depotFlights or {})[id],"Pickup flight still reserved")
  local slots=pickupDeficit(j,m.cargo)
  local r=j.pickupRepair
  if not r or r.nonce~=m.nonce then
   assert(not r or m.nonce>r.nonce,"Stale pickup repair")
   r={nonce=m.nonce,phase="PREP",slots=slots};j.pickupRepair=r;scans[d.name]=nil;save()
  else assert(sameSlots(r.slots,slots),"Pickup inventory changed during repair")end
  if r.phase=="PREP"then
   if not archive(d)then reply(id,m,{status="WAIT",detail="Returning surplus dock cargo"});return end
   r.phase="FILL";scans[d.name]=nil;save()
  end
  if r.phase=="FILL"then
   local ok,why=fill(d,r.slots);if not ok then reply(id,m,{status="WAIT",detail=why});return end
   r.phase="READY";save()
  end
  reply(id,m,{status="OK"});return
 elseif m.kind=="loaded"then
  assert(j.phase=="READY"or j.phase=="LOADED","Wrong pickup phase")
  local d=S.docks[j.dock]
  assert(C.eq(m.pos,d.pos)and S.leases[j.dock]==id,"Pickup requires leased dock")
  if m.capLoad==1 then
   assert(#pickupDeficit(j,m.cargo)==0,"Pickup manifest incomplete")
   if j.phase=="READY"and not archive(d)then reply(id,m,{status="WAIT",detail="Returning surplus dock cargo"});return end
  else assert(not next(stageList(d)),"Pickup not physically empty")end
  j.pickupRepair=nil;j.phase="LOADED";save();reply(id,m,{status="OK"});return
 elseif m.kind=="flight_redirect"then
  assert(m.capRedirect==1 and C.eq(m.target,S.parks[id]),"Recall diversion requires own park")
  assert(m.pos and C.integer(m.pos.x)and C.integer(m.pos.y)and C.integer(m.pos.z)and C.integer(m.nonce),"Malformed diversion")
  assert(not (S.depotFlights or {})[id]and not (S.localProbes or {})[id],"Complete local flight/probe before diverting")
  local spread=S.wave and (S.wave.spread or {})[id]
  if spread then
   assert(m.capNav==1 and S.wave.cancelled and spread.nonce==m.nonce,"Cannot redirect active group approach")
   S.wave.spread[id]=nil
   airSet(id,{id=id,nonce=m.nonce,from=m.pos,target=m.pos,waiting=true,redirect=true});save()
  end
  if spreadPending()then reply(id,m,{status="WAIT",detail="Clearing short group approach routes"});return end
  if S.wave and S.wave.probe then reply(id,m,{status="WAIT",detail="Group GPS probe reserved"});return end
  local f=airFor(id)
  if f then assert(f.nonce==m.nonce,"Recall nonce differs from reserved flight")end
  -- The worker checkpoints the changed target BEFORE requesting its
  -- diversion, and stays stationary until permission. Preserve that exact
  -- occupied point but free the abandoned portion of its old path.
  if f and f.redirect and not f.waiting and C.eq(f.target,m.target)then reply(id,m,{status="OK"});return end
  assert(not S.lastFlight or S.lastFlight[id]~=m.nonce,"Cannot redirect completed flight")
  if not f or not f.waiting then
   f={id=id,nonce=m.nonce,from=m.pos,target=m.pos,waiting=true,redirect=true};airSet(id,f);save()
  else assert(C.eq(f.from,m.pos),"Waiting recall position changed")end
  local p=S.parks[id]
  local fuel=m.fuel=="unlimited"and math.huge or tonumber(m.fuel)or 0
  local need=math.abs(cruise-m.pos.y)+math.abs(cruise-p.y)+math.abs(m.pos.x-p.x)+math.abs(m.pos.z-p.z)+4
  if fuel<need then reply(id,m,{status="WAIT",detail="Need fuel for safe recall"});return end
  local candidate={id=id,nonce=m.nonce,target=p,from=m.pos,redirect=true}
  for _,localFlight in pairs(S.depotFlights or {})do
   if globalConflicts(localFlight.row,candidate)then reply(id,m,{status="WAIT",detail="Recall depot row reserved"});return end
  end
  if airConflict(candidate,id)then reply(id,m,{status="WAIT",detail="Waiting for crossing recall corridor"});return end
  airSet(id,candidate);save();reply(id,m,{status="OK"});return
 elseif m.kind=="flight"then
  if m.route=="spread"then
   local w=assert(S.wave,"No active convoy");assert(j.group and w.members[id]==j.task,"No assigned group approach")
   assert(m.pos and m.target and C.integer(m.nonce),"Malformed group approach")
   w.spread=w.spread or {}
   local f=w.spread[id]
   if f then
    assert(f.nonce==m.nonce and C.eq(f.target,m.target),"Interrupted group approach differs")
    reply(id,m,{status="OK",flightLevel=f.level or cruise});return
   end
   -- DEPOT does not authorize another approach. Existing short routes finish
   -- without placing anything; recalls then get an exclusive normal lane.
   if w.cancelled then reply(id,m,{status="RECALL"});return end
   local first=resumePoint(j)
   local outbound=w.stage==4 and j.phase=="ASSEMBLED"and C.eq(m.pos,groupTarget(id,3))and C.eq(m.target,C.xyz(first.x,cruise-1,first.z))
   local last=tasks[j.task].points[#tasks[j.task].points]
   local originOK=C.eq(m.pos,C.xyz(last.x,last.y+1,last.z))or(m.capNav==1 and ownsStrip(j,m.pos)and m.pos.y==cruise-1)
   local inbound=w.stage==6 and j.phase=="BUILD"and m.cursor==#tasks[j.task].points and originOK and C.eq(m.target,groupTarget(id,6))
   assert(outbound or inbound,"Not at reserved approach origin")
   if anyAir()or w.probe or next(S.depotFlights or {})then reply(id,m,{status="WAIT",detail="Waiting for clear group approach"});return end
   local function clear(candidate)
    for _,other in pairs(w.spread)do if airOverlap(candidate,other)then return false end end
    for _,probe in pairs(S.localProbes or {})do if probeAirConflict(probe,candidate)then return false end end
    -- A stationary convoy member can share X/Z with another tier. Check
    -- actual swept cells (not probe margins) against its occupied block.
    local a,b,h=candidate.from,candidate.target,candidate.level
    for other in pairs(w.members)do if other~=id and not w.spread[other]then
     local r=S.reports[other];local p=r and r.pos
     if p then
      local function between(v,x,y)return v>=math.min(x,y)and v<=math.max(x,y)end
      if p.x==a.x and p.z==a.z and between(p.y,a.y,h)
       or p.y==h and p.z==a.z and between(p.x,a.x,b.x)
       or p.y==h and p.x==b.x and between(p.z,a.z,b.z)
       or p.x==b.x and p.z==b.z and between(p.y,h,b.y)then return false end
     end
    end end
    return true
   end
   local candidate={id=id,nonce=m.nonce,from=m.pos,target=m.target,level=outbound and m.pos.y or m.target.y}
   if not w.outLevels or m.capTier~=1 or not clear(candidate)then candidate.level=cruise end
   if not clear(candidate)then reply(id,m,{status="WAIT",detail="Nearby group flight corridor"});return end
   w.spread[id]=candidate;save();reply(id,m,{status="OK",flightLevel=candidate.level});return
  end
  assert(allowedFlight(id,j,m.target),"Destination not in assigned task/dock/park")
  if spreadPending()then reply(id,m,{status="WAIT",detail="Clearing short group approach routes"});return end
  if m.route=="depot"then requestDepot(id,j,m);return end
  if S.wave and S.wave.probe then reply(id,m,{status="WAIT",detail="Group GPS probe reserved"});return end
  assert(not (S.depotFlights or {})[id]and not (S.localProbes or {})[id],"Finish local flight/probe first")
  local f=airFor(id)
  if f then
   assert(not f.waiting and f.nonce==m.nonce and C.eq(f.target,m.target),"Interrupted air corridor differs")
   reply(id,m,{status="OK"});return
  end
  assert(m.pos and C.integer(m.pos.x)and C.integer(m.pos.y)and C.integer(m.pos.z)and C.integer(m.nonce),"Malformed air corridor")
  local candidate={id=id,nonce=m.nonce,target=m.target,from=m.pos}
  if airConflict(candidate,id)then reply(id,m,{status="WAIT",detail="Waiting for crossing flight corridor"});return end
  for _,f in pairs(S.depotFlights or {})do
   if globalConflicts(f.row,candidate)then reply(id,m,{status="WAIT",detail="Depot row crossing reserved"});return end
  end
  airSet(id,candidate);save();reply(id,m,{status="OK"});return
 elseif m.kind=="flight_done"then
  if S.lastFlight and S.lastFlight[id]==m.nonce then reply(id,m,{status="OK"});return end
  if m.route=="spread"then
   local w=assert(S.wave,"No group approach");local f=(w.spread or {})[id]
   assert(f and f.nonce==m.nonce and C.eq(m.pos,f.target),"Group approach not at target")
   w.spread[id]=nil
  elseif m.route=="depot"then
   local f=(S.depotFlights or {})[id]
   assert(f and f.nonce==m.nonce and C.eq(m.pos,f.target),"Local flight not confirmed at target")
   S.depotFlights[id]=nil
  else
   local f=airFor(id)
   assert(f and not f.waiting and f.nonce==m.nonce and C.eq(m.pos,f.target),"Flight not confirmed at target")
   airClear(id)
  end
  S.lastFlight=S.lastFlight or {};S.lastFlight[id]=m.nonce;save();reply(id,m,{status="OK"});return
 elseif m.kind=="departed"then
  if j.phase=="BUILD"then reply(id,m,{status="OK"});return end
  local b=resumePoint(j)
  assert((j.phase=="LOADED"or j.group and j.phase=="ASSEMBLED")and m.pos and m.pos.x==b.x and m.pos.z==b.z and m.pos.y==cruise-1,"Not at first build column")
  if j.dock then assert(S.leases[j.dock]==id,"Dock lease lost");S.leases[j.dock]=nil;j.dock=nil end
  j.phase="BUILD"
  if j.group and S.wave and not S.wave.cancelled then
   assert(S.wave.stage==4,"Group not assembled for work");S.wave.departed[id]=true
   if waveAll(S.wave.departed)then S.wave.stage=5 end
  end
  save();reply(id,m,{status="OK"});return
 elseif m.kind=="return"then
  assert(j.phase=="BUILD"or j.phase=="RETURN","Wrong return stage")
  if j.group and S.wave and not S.wave.cancelled then assert(S.wave.stage>=10,"Wait for the entire return convoy")end
  assert(m.cursor==#tasks[j.task].points,"Task not fully checkpointed")
  if j.phase=="BUILD"then local d=freeDock(id,j.depotCruise~=nil);if not d then reply(id,m,{status="WAIT",detail="Waiting for free return dock"});return end
   S.leases[d]=id;j.dock=d;j.phase="RETURN";returnSnapshot(j,S.docks[d],m);save()end
  reply(id,m,{status="OK",dock=j.dock,dockPos=S.docks[j.dock].pos});return
 elseif m.kind=="finish"then
  assert(j.phase=="RETURN"and m.cursor==#tasks[j.task].points and C.eq(m.pos,S.parks[id]),"Not completed at park")
  assert(S.leases[j.dock]==id and not (S.localProbes or {})[id],"Return dock lease or GPS probe unresolved")
  -- Fail open: a full/disconnected void never holds up a finished Turtle.
  local ok,more=pcall(voidReturned,j)
  if ok and more then reply(id,m,{status="WAIT",detail="Sorting unused returns"});return end
  if not ok then print("Void unavailable; remaining returns kept: "..tostring(more))end
  for k,q in pairs(taskMaterials(tasks[j.task]))do remaining[k]=math.max(0,(remaining[k]or 0)-q)end
  S.leases[j.dock]=nil;S.jobs[id]=nil;S.done[j.task]=true;S.lastDone=S.lastDone or {};S.lastDone[id]=j.task;if S.wave and not next(S.jobs)and S.wave.stage~=0 then S.wave=nil end;launchReady();save();finishRecall();advanceWindow();reply(id,m,{status="OK"});return
 end
 reply(id,m,{status="ERROR",detail="Unknown request"})
end
local function accept(id,m)
 if type(m)=="table"and S.lastDone and S.lastDone[id]==m.task and not S.jobs[id]then
  if m.kind=="finish"then reply(id,m,{status="OK"});return end
  if m.kind=="stage"and S.skipOnly and S.skipOnly[m.task]then reply(id,m,{status="FINISHED"});return end
 end
 local ok,e=pcall(handle,id,m)
 if not ok and type(m)=="table"and m.req and (worker(id)or id==S.remoteID)then reply(id,m,{status="ERROR",detail=tostring(e)})end
end
local page=1;local mon=peripheral.find("monitor")
local function draw(t)
 local w,h=t.getSize()
 local function row(y,s,fg,bg)
  if y>h or y<=0 then return end;t.setCursorPos(1,y)
  if t.isColor()then t.setTextColor(fg or colors.white);t.setBackgroundColor(bg or colors.black)end
  t.write((s..string.rep(" ",w)):sub(1,w))
 end
 row(1," UNIVERSAL SCHEMATIC BUILDER",colors.white,colors.blue)
 row(2," "..tostring(S.project or "NO PROJECT").."  "..(S.finished and "DELIVERED"or S.drain and "RETURN QUEUED"or S.active and "RUNNING"or"PAUSED"),colors.cyan)
 local done=doneCount()
 for id,j in pairs(S.jobs)do local r=S.reports[id];if r then done=done+math.min(#tasks[j.task].points,r.cursor or 0)end end
 row(3,("%d / %d blocks | %d workers"):format(done,P and P.total or 0,#S.ids),colors.lime)
 local win=windows and windows[S.window or 1]; local waveStatus=""
 if S.wave and not S.wave.cancelled then local w=S.wave;local n,loaded=0,0;for id in pairs(w.members)do n=n+1;if w.loaded[id]then loaded=loaded+1 end end
  waveStatus=w.stage==0 and (" | LOAD "..loaded.."/"..n)or (" | GROUP "..w.stage.."/10")
 end
 row(4,"Region "..tostring(win or "-")..(depot and (" | Depot Y"..depot.level)or" | 5x5 max")..waveStatus)
 if win then local a,b=win:match("^(-?%d+):(-?%d+)$");a,b=tonumber(a),tonumber(b);row(5,("Chunks X%d..%d Z%d..%d"):format(a*5,a*5+4,b*5,b*5+4),colors.yellow)else row(5,"")end
 local per=math.max(1,h-8)
 page=math.max(1,math.min(page,math.ceil(#S.ids/per)))
 for i=1,per do local id=S.ids[(page-1)*per+i];local r=id and(S.reports[id]or {})
  row(i+5,id and (id.." "..workerStatus(id,r).." "..C.pos(r.pos))or"")
 end
 row(h-2,"PAGE "..page.."/"..math.ceil(#S.ids/per))
 row(h-1,"[S] START     [P] PAUSE    [N] NEXT",colors.white,colors.blue)
 row(h,"[D] DEPOT   [Q] EXIT")
end
local function display()draw(term);if mon then pcall(draw,mon)end end
local function start()
 if not(S.confirmed and not S.finished and tasks)then local reason="Select, place, confirm a project first";print(reason);return false,reason end
 for _,id in ipairs(S.ids)do
  if not S.ready[id]or not seen[id]or os.clock()-seen[id]>15 then local reason="Wait for worker "..id;print(reason);return false,reason end
  local r=S.reports[id]or {}
  if (S.place.repair and r.capRepair~=1)or(P.version=="USB2"and r.capPlan~=2)then local reason="Update worker "..id.." before starting";print(reason);return false,reason end
  if r.capLoad~=1 or r.capRejoin~=1 or r.capTier~=1 then local reason="Update worker "..id.." for group resume before START";print(reason);return false,reason end
 end
 if S.groupMode and not next(S.jobs)and cruise>=255 then local reason="Group mode requires cruise below Y255";print(reason);return false,reason end
 local ok,reason=regroupParked();if not ok then print(reason);return false,reason end
 S.drain=nil;for _,j in pairs(S.jobs)do j.recalled=nil end;S.active=true;S.controlEpoch=(S.controlEpoch or 0)+1;save();pushControl();return true,"Started"
end
local function depot()
 S.drain=true;S.active=true;if S.wave then if next(S.jobs)then S.wave.cancelled=true;if not S.wave.probe then S.wave.probePending=nil;S.wave.holds=nil end else S.wave=nil end end;S.controlEpoch=(S.controlEpoch or 0)+1;save();pushControl();finishRecall()
end
local function remoteStatus()
 local done=doneCount()
 local list,online,working,docks,parked= {},0,0,0,0
 for _,id in ipairs(S.ids)do
  local r=S.reports[id]or {};local j=S.jobs[id]
  local fresh=seen[id]and os.clock()-seen[id]<15
  if fresh then online=online+1 end
  if fresh and C.eq(r.pos,S.parks[id])and (not j or j.recalled)then parked=parked+1 end
  if j then
   if not j.recalled then working=working+1 end
   local task=tasks and tasks[j.task];if task and r then done=done+math.min(#task.points,math.max(0,tonumber(r.cursor)or 0))end
  end
  list[#list+1]={id=id,status=workerStatus(id,r):sub(1,35),phase=j and j.phase or nil}
 end
 for _ in pairs(S.leases)do docks=docks+1 end
 local win=windows and windows[S.window or 1];local cx,cz=win and win:match("^(-?%d+):(-?%d+)$")
 -- Multiple captures must be assigned explicitly (Lua and/or returns a single value).
 if win then cx,cz=win:match("^(-?%d+):(-?%d+)$")end
 return {status="REMOTE",project=S.project or "NO PROJECT",mode=S.finished and "DELIVERED"or S.drain and S.active and "DEPOT / DRAIN"or S.active and "RUNNING"or"PAUSED",confirmed=S.confirmed,
  total=P and P.total or 0,done=done,workers=#S.ids,online=online,working=working,parked=parked,
  docks=docks,dockTotal=#S.docks,region=S.window or 0,regions=windows and #windows or 0,
  cx=cx and tonumber(cx)*5 or nil,cz=cz and tonumber(cz)*5 or nil,list=list,preview=S.preview}
end
remoteRequest=function(id,m)
 if type(m.req)~="string"or #m.req>96 or #m.req<1 then return end
 if m.kind=="remote_view"then reply(id,m,remoteStatus());return end
 if m.command~="START"and m.command~="PAUSE"and m.command~="DEPOT"then
  local v=remoteStatus();v.ok=false;v.detail="Unknown remote command";reply(id,m,v);return
 end
 local ok,detail=true,""
 if S.remoteLast and S.remoteLast.req==m.req then
  ok,detail=S.remoteLast.ok,S.remoteLast.detail
 else
  if m.command=="START"then
   -- Keep existing host authorisation checks; repeated start is not a new task.
   ok,detail=start()
  elseif m.command=="PAUSE"then S.active=false;detail="Paused";save()
  else depot();detail= S.drain and "Depot queued: checkpoint and park"or"Fleet idle; depot complete" end
  S.remoteLast={req=m.req,ok=not not ok,detail=detail};save()
 end
 local v=remoteStatus();v.ok=not not ok;v.detail=detail;reply(id,m,v)
end
local function chatCommand(player,message)
 if not S.chatowner or type(player)~="string"or player:lower()~=S.chatowner:lower()or type(message)~="string"then return end
 local args=words(message)
 if args[1]~="!build"then return end
 local ok,e=pcall(function()
  if args[2]=="place"then
   idle();assert(P and not S.confirmed,"Select an unconfirmed project")
   local p=C.xyz(args[3],args[4],args[5]);p.rot=assert(C.integer(args[6]or 0));p.mirror=args[7]=="mirror";p.repair=S.repairMode or false
   assert(p.rot==0 or p.rot==90 or p.rot==180 or p.rot==270,"Invalid rotation")
   cruise=checkPlacement(p);tasks,windows=C.plan(P,p);S.place=p;configureDepot();save();print("Placement set by "..player)
  elseif args[2]=="pause"then S.active=false;save()
  elseif args[2]=="depot"then depot()
  elseif args[2]=="confirm"then
   idle();assert(tasks and not S.confirmed,"Select/place project first")
   S.confirmed=true;S.window=1;save();print("Placement confirmed; press S to begin.")
  elseif args[2]=="start"then start()end
 end)
 if not ok then print("Chat command rejected: "..tostring(e))end
end
-- The receiver runs independently while a peripheral call or checkpoint
-- yields. One pending RPC per worker preserves fairness and prevents a retry
-- storm. Control events are queued separately and take priority.
local function newInbox()
 local queue,pending,controls={},{},{}
 local B={}
 function B.push(e,a,b,c,d)
  if e=="rednet_message"and c==C.proto and type(b)=="table" and b.req and (worker(a)or a==S.preview or a==S.remoteID)then
   if a==S.remoteID and b.kind=="remote_cmd"then
    if #controls<64 then controls[#controls+1]={e,a,b,c,d}end
   else
    if not pending[a]then queue[#queue+1]=a end
    pending[a]={e,a,b,c,d}
   end
  elseif e=="char"or e=="chat_message"or e=="monitor_touch"then
   if #controls<64 then controls[#controls+1]={e,a,b,c,d}end
  end
 end
 function B.pop()
  if #controls>0 then return table.remove(controls,1)end
  local id=table.remove(queue,1)
  if id then local m=pending[id];pending[id]=nil;return m end
 end
 return B
end
if USB_TEST then return {handle=accept,state=function()return S end,start=start,chat=chatCommand,view=view,newInbox=newInbox,workerStatus=workerStatus}end
local inbox=newInbox()
local function receive()
 while true do inbox.push(os.pullEvent())end
end
local function dispatch()
 local lastDraw=-10;local burst=0
 while true do
  local packet=inbox.pop()
  if packet then
   local e,a,b,c,d=(table.unpack or unpack)(packet,1,5)
   if e=="rednet_message"then accept(a,b)
   elseif e=="chat_message"then chatCommand(b,c)
   elseif e=="char"then
    if a:lower()=="s"then start()
    elseif a:lower()=="p"then S.active=false;save()
    elseif a:lower()=="d"then depot()
    elseif a:lower()=="n"then page=page+1;local _,h=term.getSize();if page>math.ceil(#S.ids/math.max(1,h-8))then page=1 end
    elseif a:lower()=="q"then S.active=false;save();return end
   elseif e=="monitor_touch"and mon then
    local _,h=mon.getSize();if c==h-1 then if b<=10 then start()elseif b<=24 then S.active=false;save()else page=page+1 end end
   end
  end
  if os.clock()-lastDraw>.5 then lastDraw=os.clock();display()end
  -- Always yield periodically even with a full queue; all incoming events
  -- reach the receiver coroutine, including arrivals during inventory calls.
  if packet then
   burst=burst+1;if burst>=8 then burst=0;sleep(0)end
  else burst=0;sleep(.05)end
 end
end
parallel.waitForAny(receive,dispatch)
