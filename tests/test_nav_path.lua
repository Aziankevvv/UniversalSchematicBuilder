local C=dofile("usb_common.lua")
local function path(sy,sz,gy,gz,blocked,minY,maxY)
 return C.localPath(sy,sz,gy,gz,minY or 1,maxY or 20,-16,-1,function(y,z)return blocked[y..":"..z]==true end)
end
local p=assert(path(5,-16,5,-1,{}));assert(#p==15 and p[#p].y==5 and p[#p].z==-1)
p=assert(path(5,-16,5,-14,{["5:-15"]=true}));assert(#p==4,"Detour was not shortest")
for _,q in ipairs(p)do assert(q.z>=-16 and q.z<=-1 and not(q.y==5 and q.z==-15))end
p=assert(path(5,-16,10,nil,{["6:-16"]=true}));assert(#p==6 and p[#p].y==10)
assert(not path(5,-16,5,-15,{["5:-15"]=true}),"Blocked exact target accepted")
assert(not path(5,-16,5,-17,{}),"Path crossed exclusive strip")
print("PASS: shortest direct path, obstacle detour, alternative escape, blocked destination and negative-chunk bounds")
