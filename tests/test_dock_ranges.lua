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
 E.rednet={open=function()end};E.dofile=function(n)return assert(loadfile(n,"t",E))()end
 local ok,err=pcall(assert(loadfile("usb_host.lua","t",E)),"setup","new")
 local C=E.dofile("usb_common.lua")
 return ok,err,C.load("usb_host_state")
end
local function inputs(range,a,b,confirm)
 return {"2001-2064","990 66 1972","16",range,a,b,confirm or "YES","2065","NONE","YES"}
end
local ok,err,S=run(inputs("100-115","1000 63 2000","1000 63 2015"))
assert(ok,err);assert(#S.ids==64 and #S.docks==16)
for i,d in ipairs(S.docks)do assert(d.name=="minecraft:ironchest_crystal_"..(99+i));assert(d.pos.x==1000 and d.pos.y==64 and d.pos.z==1999+i)end
ok,err,S=run(inputs("100-115","1000 63 2015","1000 63 2000"))
assert(ok,err);for i,d in ipairs(S.docks)do assert(d.pos.z==2016-i)end
for _,case in ipairs({
 {"100-115","1000 63 2000","1000 63 2014"},
 {"100-115","1000 63 2000","1000 64 2015"},
 {"100-115","1000 63 2000","1001 63 2014"},
 {"100-115","1000 63 2000","1000 63 2015","NO"},
 {"115-100","1000 63 2000","1000 63 2015"},
 {"100-116","1000 63 2000","1000 63 2016"},
})do
 ok,err,S=run(inputs(table.unpack(case)));assert(not ok and not S,"Invalid row saved")
end
ok,err,S=run(inputs("100-115","1000 63 2000","1000 63 2015"),106)
assert(not ok and not S and tostring(err):find("106",1,true))
ok,err,S=run({"2001","990 66 1972","1","1","minecraft:ironchest_crystal_100","1000 63 2000","2065","NONE","YES"})
assert(ok,err);assert(#S.docks==1 and S.docks[1].pos.y==64)
print("PASS: actual 64-worker setup, all 16 chests discovered, both directions, physical confirmation, invalid/missing rows refused, manual setup preserved")
