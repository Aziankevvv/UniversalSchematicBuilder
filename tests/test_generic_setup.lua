local files={}
local function strict(v,seen)
 if type(v)=="table"then seen=seen or{};assert(not seen[v],"Cannot serialize table with recursive entries");seen[v]=true
  local t={"{"};for k,x in pairs(v)do t[#t+1]="["..strict(k,seen).."]="..strict(x,seen)..","end;t[#t+1]="}";return table.concat(t)
 elseif type(v)=="string"then return string.format("%q",v)else return tostring(v)end
end
local E=setmetatable({}, {__index=_G});E._G=E;E.fs={exists=function(n)return files[n]~=nil end,delete=function(n)files[n]=nil end,move=function(a,b)assert(files[a]);files[b]=files[a];files[a]=nil end}
E.fs.open=function(n,m)if m:sub(1,1)=="r"and not files[n]then return nil end;local b=m:sub(1,1)=="r"and files[n]or"";return{readAll=function()return b end,write=function(s)b=b..s end,close=function()if m:sub(1,1)=="w"then files[n]=b end end}end
E.textutils={serialize=strict,unserialize=function(s)return assert(load("return "..s))()end}
E.sleep=function()end;E.print=function()end;E.read=function()return "YES"end
E.os=setmetatable({getComputerID=function()return 2000 end,clock=function()return 0 end},{__index=os})
E.peripheral={call=function(n,m)if m=="size"then return 108 else return{}end end,getType=function(s)return s=="left"and"modem"end,wrap=function()return{isWireless=function()return true end}end,find=function()return nil end}
E.rednet={open=function()end}
E.dofile=function(n)return assert(loadfile(n,"t",E))()end
local C=E.dofile("usb_common.lua");local profile=C.profile();assert(#profile.ids==64)
local generic={};for i=2001,2064 do generic[#generic+1]=i end
local legacy={ids=generic,remote={id=2065},parks={},reports={},docks={},sources={source={size=108}},active=false}
for i,id in ipairs(generic)do local p=C.xyz(2128+2*((i-1)%16),166,6192+2*math.floor((i-1)/16));legacy.parks[i]=p;legacy.reports[id]={pos=C.xyz(p.x,p.y,p.z)}end
for i=1,16 do legacy.docks[i]={pickup="chest_"..i,pos=C.xyz(2143+i-1,160,6200)}end
C.save("luna_group_host_state",legacy);C.save("luna_group_host_state",legacy)
local a,b=files["luna_group_host_state.a"],files["luna_group_host_state.b"]
assert(loadfile("usb_host.lua","t",E))("setup","eclipse")
local S=C.load("usb_host_state");assert(#S.ids==64 and #S.docks==16 and S.preview==2065 and S.chatowner==nil)
assert(files["luna_group_host_state.a"]==a and files["luna_group_host_state.b"]==b,"Old state mutated")
for i,id in ipairs(legacy.ids)do assert(C.eq(S.parks[id],legacy.parks[i]));assert(S.docks[(i-1)%16+1].pos.y==161)end
S.chatowner="ExampleOwner";C.save("usb_host_state",S)
local f=assert(io.open("examples/Crystal-Pavilion.schematic","rb"));local gzip=f:read("*a");f:close()
E.bit32={bxor=function(a,b)return (a~b)&0xffffffff end,rshift=function(a,n)return (a&0xffffffff)>>n end}
E.http={get=function(url,headers,binary)assert(binary and url:find("raw.githubusercontent.com",1,true));return {readAll=function()return gzip end,close=function()end}end}
assert(loadfile("usb_host.lua","t",E))("import","TEST","https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/examples/Crystal-Pavilion.schematic")
assert(loadfile("usb_host.lua","t",E))("select","TEST")
assert(files["usb_project_TEST.usb"],"Raw GitHub import not saved")
E.USB_TEST=true;local H=assert(loadfile("usb_host.lua","t",E))("run")
H.chat("OtherPlayer","!build place 2200 160 6200 90")
assert(not H.state().place,"Unauthorized chat command accepted")
H.chat("ExampleOwner","!build place 2200 160 6200 90 mirror")
assert(H.state().place.x==2200 and H.state().place.rot==90 and H.state().place.mirror)
local r=H.view({pos=C.xyz(2200,160,6200)})
assert(r.status=="VIEW"and r.w==9 and r.l==7 and #r.boxes>0 and #r.boxes<=192)
assert(not H.state().confirmed,"Placement starts build without confirmation")
H.chat("OtherPlayer","!build confirm");assert(not H.state().confirmed)
H.chat("ExampleOwner","!build confirm");assert(H.state().confirmed and not H.state().active)
H.chat("ExampleOwner","!build start");assert(not H.state().active,"Started without workers")
print("PASS: generic 64-ID Eclipse import unchanged old checkpoints; 16 exact docks; authorized chat placement, projected rotation and explicit confirmation; unregistered start refused")
