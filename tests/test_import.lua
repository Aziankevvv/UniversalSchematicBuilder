sleep=function()end
bit32={bxor=function(a,b)return (a~b)&0xffffffff end,rshift=function(a,n)return (a&0xffffffff)>>n end}
local I=dofile("usb_import.lua")
local function bytes(p)local f=assert(io.open(p,"rb"));local s=f:read("*a");f:close();return s end
local input=bytes(arg[1]or"examples/Crystal-Pavilion.schematic")
local data,report=I.convert(input)
local py=bytes(arg[2]or"examples/Crystal-Pavilion.usb")
assert(data==py,"Lua/Python conversion mismatch: "..#data.." vs "..#py)
print("PASS "..report.." | identical to independent Python conversion")
local C=dofile("usb_common.lua")
local p=C.parse(data)
for _,rot in ipairs({0,90,180,270})do
 local tasks,w=C.plan(p,{x=2150,y=160,z=6200,rot=rot,mirror=true})
 local total,seen=0,{}
 for _,t in ipairs(tasks)do
  assert(C.stacks(t.need,p.palette)<=15);total=total+#t.points
  for _,b in ipairs(t.points)do local k=b.x..","..b.y..","..b.z;assert(not seen[k],"Duplicate point");seen[k]=true end
 end
 assert(total==p.total)
 print("PASS "..rot.." degrees, mirror: "..#tasks.." batches in "..#w.." regions")
end
local corrupt=input:sub(1,-9)..string.char((input:byte(-8)+1)%256)..input:sub(-7)
assert(not pcall(I.convert,corrupt),"Corrupted GZIP accepted")
print("PASS corrupted GZIP rejected")
