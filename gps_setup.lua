-- Universal Schematic Builder: four-host GPS setup (CC:Tweaked 1.89.2)
local args = {...}
local PROTO = "usb.gps.setup.v1"
local function fail(s) error(s, 0) end
local function int(n, lo, hi)
  n = tonumber(n)
  if not n or n ~= math.floor(n) or n < lo or n > hi then return nil end
  return n
end
local function askInt(label, default, lo, hi, nonzero)
  while true do
    write(label .. (default~=nil and (" ["..default.."]") or "") .. ": ")
    local s=read()
    local n=int(s=="" and default or s,lo,hi)
    if n and (not nonzero or n~=0) then return n end
    print("Enter a valid whole number.")
  end
end
local function coords(p)
  return ("%d %d %d"):format(p.x,p.y,p.z)
end
local function valid(p)
  return type(p)=="table" and int(p.x,-30000000,30000000) and int(p.y,0,255) and int(p.z,-30000000,30000000)
end
local function wireless()
  for _,n in ipairs(peripheral.getNames()) do
    if peripheral.getType(n)=="modem" then
      local m=peripheral.wrap(n)
      if m.isWireless and m.isWireless() then return n end
    end
  end
  fail("Connect an Ender Modem to this GPS computer first.")
end
local function saveStartup(p)
  assert(valid(p),"Invalid GPS position")
  local code='shell.run("gps","host","'..p.x..'","'..p.y..'","'..p.z..'")\n'
  local temp="gps_setup_startup.tmp"
  if fs.exists(temp) then fail("Temporary startup exists; check "..temp.." before retrying.") end
  for _,name in ipairs({"startup","startup.lua"}) do
    if fs.exists(name) and fs.isDir(name) then fail(name.." is a directory; use a dedicated GPS computer.") end
  end
  local h=assert(fs.open(temp,"w")); h.write(code); h.close()
  h=assert(fs.open(temp,"r")); local data=h.readAll(); h.close()
  -- Older text readers can omit a final newline.
  if data~=code and data~=code:sub(1,-2) then fail("Startup verification failed.") end
  local moved={}
  local ok,err=pcall(function()
    for _,name in ipairs({"startup","startup.lua"}) do
      if fs.exists(name) then
        local base="gps_previous_"..name..".bak"
        local b=base; local i=1
        while fs.exists(b) do i=i+1; b=base.."."..i end
        fs.move(name,b)
        moved[#moved+1]={name,b}
      end
    end
    fs.move(temp,"startup.lua")
  end)
  if not ok then
    for i=#moved,1,-1 do
      local v=moved[i]
      if not fs.exists(v[1]) and fs.exists(v[2]) then fs.move(v[2],v[1]) end
    end
    fail("Could not install startup: "..tostring(err))
  end
  for _,v in ipairs(moved) do print("Backup: "..v[2]) end
  print("GPS startup saved: "..coords(p))
end
local function runGPS(p,side)
  if rednet.isOpen(side) then rednet.close(side) end
  print("Starting GPS host at "..coords(p))
  shell.run("gps","host",tostring(p.x),tostring(p.y),tostring(p.z))
end
local function confirm(p)
  print("Expected COMPUTER block XYZ: "..coords(p))
  print("Check the actual block with F3. Do not use the modem coordinates.")
  print("Existing startup files will be backed up.")
  write("Type YES to install: ")
  return read()=="YES"
end
local function master(side)
  print("GPS 1 - enter the real computer block coordinates once.")
  local a={x=askInt("X",nil,-30000000,30000000),y=askInt("Y",nil,0,255),z=askInt("Z",nil,-30000000,30000000)}
  print("Defaults: GPS 2 east, GPS 3 south, GPS 4 above GPS 1.")
  local dx=askInt("GPS 2 X offset",12,-10000,10000,true)
  local dz=askInt("GPS 3 Z offset",12,-10000,10000,true)
  local dy=askInt("GPS 4 Y offset",60,-255,255,true)
  local p={a,{x=a.x+dx,y=a.y,z=a.z},{x=a.x,y=a.y,z=a.z+dz},{x=a.x,y=a.y+dy,z=a.z}}
  for role=1,4 do
    if not valid(p[role]) then fail("GPS "..role.." outside coordinate limits. Restart setup.") end
    print("GPS "..role..": "..coords(p[role]))
  end
  if math.floor(a.x/16)~=math.floor(p[2].x/16) or math.floor(a.z/16)~=math.floor(p[3].z/16) then
    print("WARNING: Multiple chunks. Keep every GPS chunk loaded.")
  end
  if not confirm(a) then print("Cancelled."); return end
  saveStartup(a)
  local me=os.getComputerID()
  print("Master ID: "..me)
  print("Install this script on GPS 2, 3 and 4.")
  print("Choose JOIN, enter master ID "..me.." and role.")
  print("Keep this screen open until all three join.")
  local claims,offered={},{ }
  rednet.open(side)
  local function all() return claims[2] and claims[3] and claims[4] end
  while not all() do
    local from,m=rednet.receive(PROTO)
    if from~=me and type(m)=="table" then
      local role=int(m.role,2,4)
      if role and type(m.token)=="number" then
        if m.kind=="join" then
          local duplicate=false
          for i,id in pairs(claims) do if i~=role and id==from then duplicate=true end end
          if duplicate or (claims[role] and claims[role]~=from) then
            rednet.send(from,{kind="error",role=role,token=m.token,message="Role or computer already registered."},PROTO)
          else
            offered[role]={id=from,token=m.token}
            rednet.send(from,{kind="position",role=role,token=m.token,pos=p[role]},PROTO)
          end
        elseif m.kind=="saved" and offered[role] and offered[role].id==from and offered[role].token==m.token then
          if not claims[role] then print("GPS "..role.." configured (ID "..from..")") end
          claims[role]=from
          rednet.send(from,{kind="done",role=role,token=m.token},PROTO)
        end
      end
    end
  end
  print("All four GPS computers configured.")
  runGPS(a,side)
end
local function join(side)
  local id=int(args[2],0,2147483647) or askInt("Master Computer ID",nil,0,2147483647)
  if id==os.getComputerID() then fail("Master must be a different computer.") end
  local role=int(args[3],2,4) or askInt("GPS number (2, 3 or 4)",nil,2,4)
  rednet.open(side)
  local token=math.random(1,2147483646)
  local pos
  for attempt=1,5 do
    rednet.send(id,{kind="join",role=role,token=token},PROTO)
    local deadline=os.clock()+4
    repeat
      local from,m=rednet.receive(PROTO,math.max(0.1,deadline-os.clock()))
      if from==id and type(m)=="table" and m.role==role and m.token==token then
        if m.kind=="error" then rednet.close(side); fail(tostring(m.message)) end
        if m.kind=="position" and valid(m.pos) then pos=m.pos end
      end
    until pos or not from or os.clock()>=deadline
    if pos then break end
  end
  if not pos then rednet.close(side); fail("Master did not respond. Keep GPS 1 setup open, check ID and loaded chunks.") end
  if not confirm(pos) then rednet.close(side); print("Cancelled."); return end
  saveStartup(pos)
  local acknowledged=false
  for _=1,3 do
    rednet.send(id,{kind="saved",role=role,token=token},PROTO)
    local deadline=os.clock()+2
    repeat
      local from,m=rednet.receive(PROTO,math.max(0.1,deadline-os.clock()))
      if from==id and type(m)=="table" and m.kind=="done" and m.role==role and m.token==token then acknowledged=true end
    until acknowledged or not from or os.clock()>=deadline
    if acknowledged then break end
  end
  if not acknowledged then print("Startup saved; master acknowledgement missing. Check GPS 1 screen.") end
  runGPS(pos,side)
end
local side=wireless()
local mode=args[1]
if not mode then
  print("UNIVERSAL GPS SETUP")
  print("1 - MASTER (GPS 1)")
  print("2 - JOIN (GPS 2, 3 or 4)")
  write("Choose: ")
  local c=read()
  mode=({["1"]="master",["2"]="join"})[c]
end
if mode=="master" then master(side)
elseif mode=="join" then join(side)
else print("Usage: gps_setup master OR gps_setup join MASTER_ID ROLE") end
