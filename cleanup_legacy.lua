-- Remove obsolete Eclipse Luna code from a dedicated construction Turtle.
-- Never delete USB files, stored construction progress or unrelated files.
assert(turtle,"Run this cleanup only on a construction Turtle, not on the host.")
local programs={
 "luna_worker","luna_single_worker","luna_fleet_worker","luna_group_worker",
 "luna_host","luna_single_host","luna_fleet_host","luna_group_host",
 "luna_worker_new","luna_host_new"
}
local names={}
for _,base in ipairs(programs)do
 for _,ext in ipairs({"",".lua"})do
  local p=base..ext
  for _,suffix in ipairs({"",".previous",".update",".install"})do names[#names+1]=p..suffix end
 end
end
local function read(p)
 local f=assert(fs.open(p,"r"),"Cannot read "..p)
 local s=f.readAll();f.close();return s
end
local function oldStartup(s)
 if s:find("usb_",1,true)then return false end
 for _,p in ipairs(programs)do
  if s:find(p,1,true)then return true end
 end
 return false
end
-- First identify startup files, preserving unrelated or new USB startups.
for _,p in ipairs({"startup","startup.lua"})do
 if fs.exists(p)and not fs.isDir(p)and oldStartup(read(p))then
  local base="luna_cleanup_"..p..".bak"
  local dest=base;local i=1
  while fs.exists(dest)do i=i+1;dest=base.."."..i end
  fs.move(p,dest)
  print("Preserved old startup as "..dest)
 end
end
local n,bytes=0,0
for _,p in ipairs(names)do
 if fs.exists(p)and not fs.isDir(p)then
  local size=fs.getSize(p)
  fs.delete(p);assert(not fs.exists(p),"Could not remove "..p)
  n=n+1;bytes=bytes+size;print("Removed "..p)
 end
end
print(("Cleanup complete: %d old program files, %d bytes freed."):format(n,bytes))
print("All state files, USB programs and other files preserved.")
print("Install the new USB worker next if it is not already configured.")
