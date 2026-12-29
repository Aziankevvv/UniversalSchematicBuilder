local function strict(v,seen)
 if type(v)=="table"then seen=seen or{};assert(not seen[v],"Cannot serialize table with recursive entries");seen[v]=true
  local t={"{"};for k,x in pairs(v)do t[#t+1]="["..strict(k,seen).."]="..strict(x,seen)..","end;t[#t+1]="}";return table.concat(t)
 elseif type(v)=="string"then return string.format("%q",v)else return tostring(v)end
end
local function run(entries,missing)
 local files={}
 local E=setmetatable({}, {__index=_G});E._G=E
 E.fs={exists=function(n)return files[n]~=nil end,delete=function(n)files[n]=nil end,move=function(a,b)assert(files[a]);files[b]=files[a];files[a]=nil end}
 E.fs.open=function(n,m)if m:sub(1,1)=="r" and not files[n]then return nil end;local b=m:sub(1,1)=="r"and files[n]or"";return{readAll=function()return b end,write=function(s)b=b..s end,close=function()if m:sub(1,1)=="w"then files[n]=b end end}end
 E.textutils={serialize=strict,unserialize=function(s)return assert(load("return "..s))()end}
 E.sleep=function()end;E.print=function()end
 E.term={clear=function()end,setCursorPos=function()end}
 E.read=function()assert(#entries>0,"Unexpected prompt");return table.remove(entries,1)end
 E.os=setmetatable({getComputerID=function()return 2000 end,clock=function()return 0 end,pullEvent=function()return "char","s"end},{__index=os})
 local names={"unrelated","minecraft:ironchest_crystal_99","minecraft:ironchest_crystal_116"}
 for i=100,115 do if i~=missing then names[#names+1]="minecraft:ironchest_crystal_"..i end end
 E.peripheral={call=function(n,m)
  local found=false;for _,p in ipairs(names)do if n==p then found=true end end;assert(found,n)
  if m=="size"then return 108 else return{}end
 end,getNames=function()return names end,getType=function(s)return s=="left"and"modem"end,wrap=function()return{isWireless=function()return true end}end,find=function()return nil end}
 local replies={};E.rednet={open=function()end,send=function(id,m)replies[id]=m end};E.dofile=function(n)return assert(loadfile(n,"t",E))()end
 local ok,err=pcall(assert(loadfile("usb_host.lua","t",E)),"setup","new")
 local C=E.dofile("usb_common.lua")
 return ok,err,C.load("usb_host_state"),E,C,replies
end
local function entries(a,b)
 return {"2001-2064",a,"AUTO",b,"100-115","1000 63 2000","1000 63 2015","YES","2065","NONE","YES"}
end
local ok,err,S,E,C,R=run(entries("995 68 2000","998 68 2015"))
assert(ok,tostring(err));assert(S.autoPark and #S.ids==64)
E.USB_TEST=true
local function host()return assert(loadfile("usb_host.lua","t",E))("run")end
local H=host()
local actual={}
for i,id in ipairs(S.ids)do
 local j=(i*17+10)%64
 actual[id]=C.xyz(995+j%4,68,2000+math.floor(j/4))
end
local function reg(id,pos,good)
 H.handle(id,{kind="register",req=id,pos=C.xyz(pos.x,pos.y,pos.z),fuel=800})
 assert(R[id] and R[id].status==(good and "OK" or "ERROR"), "ID "..id.." got "..tostring(R[id]and R[id].status).." expected "..tostring(good).." detail "..tostring(R[id]and R[id].detail))
end
reg(2001,C.xyz(900,68,2000),false)
reg(2001,actual[2001],true)
reg(2002,actual[2001],false)
reg(2001,actual[2002],false)
for i=2,64 do
 local id=S.ids[i];reg(id,actual[id],true)
 if i==32 then H=host()end
end
local final=H.state()
for _,id in ipairs(final.ids)do assert(final.ready[id]and C.eq(final.parks[id],actual[id]));assert(C.eq(C.load("usb_host_state").parks[id],actual[id]))end
local nope=pcall(assert(loadfile("usb_host.lua","t",E)),"parkauto");assert(not nope)
for _,pair in ipairs({{"995 68 2000","998 68 2014"},{"995 68 2000","998 69 2015"},{"997 68 2000","1000 68 2015"}})do
 ok,err,S=run(entries(pair[1],pair[2]));assert(not ok and not S,tostring(err))
end
ok,err,S=run(entries("990 68 2000","990 68 2063"));assert(ok,tostring(err));assert(S.parks[2064].z==2063)
ok,err,S,E,C,R=run(entries("990 68 2000","990 68 2063"))
assert(ok,tostring(err))
local q={"995 68 2000","998 68 2015","YES"};E.read=function()return table.remove(q,1)end
assert(loadfile("usb_host.lua","t",E))("parkauto")
S=C.load("usb_host_state");assert(S.autoPark and S.parks[2001].x==995 and S.parks[2064].x==998 and S.parks[2064].z==2015)
print("PASS: packed 4x16 and single rows; 64 shuffled registrations, duplicates and out-of-bounds denied, restart safe; no re-map after registration; park/dock collision refused.")
