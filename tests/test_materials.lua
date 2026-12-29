sleep=function()end
bit32={bxor=function(a,b)return (a~b)&0xffffffff end,rshift=function(a,n)return (a&0xffffffff)>>n end}
local function read(p)local f=assert(io.open(p,"rb"));local s=f:read("*a");f:close();return s end
local manifest,report,counts=dofile("usb_materials.lua").list(read("modern-buildingSquared.schematic"))
assert(manifest==read("modern-buildingSquared.materials.txt"))
assert(counts["minecraft:snow@0"]==207416)
assert(counts["minecraft:stone_slab@0"]==205934)
assert(not counts["minecraft:water@0"])
local sum=0;for _,n in pairs(counts)do sum=sum+n end
assert(sum==526485 and report:find("100501",1,true))
print("PASS: exact material manifest, double slab times two, water excluded.")
