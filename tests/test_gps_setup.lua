local now=0
local comps={}
local function add(id, inputs, args, startup)
  local c={id=id,inputs=inputs,inbox={},files=startup or {},log={},open=false}
  comps[id]=c
  local env=setmetatable({},{__index=_G})
  env.print=function(...) c.log[#c.log+1]=table.concat({...}," ") end
  env.write=function() end
  env.read=function() assert(#inputs>0,"unexpected read "..id);return table.remove(inputs,1) end
  env.peripheral={getNames=function()return {"left","right"} end,getType=function()return "modem" end,wrap=function(n)return {isWireless=function()return n=="right" end}end}
  env.os={clock=function()return now end,getComputerID=function()return id end}
  env.fs={
    exists=function(p)return c.files[p]~=nil end,isDir=function()return false end,
    move=function(a,b)assert(c.files[a] and not c.files[b]);c.files[b]=c.files[a];c.files[a]=nil end,
    open=function(p,m)
      if m=="w" then return {write=function(s)c.files[p]=s end,close=function()end} end
      if c.files[p] then return {readAll=function()return (c.files[p]:gsub("\n$",""))end,close=function()end} end
    end}
  env.shell={run=function(...) c.started={...};return true end}
  env.rednet={
    open=function(n)assert(n=="right");c.open=true end,
    close=function()c.open=false end,isOpen=function()return c.open end,
    send=function(to,m,p)
      if comps[to] and comps[to].open then table.insert(comps[to].inbox,{id,m,p}) end
    end,
    receive=function(p,t)
      local stop=t and now+t
      while true do
        for i,v in ipairs(c.inbox) do if v[3]==p then table.remove(c.inbox,i);return table.unpack(v) end end
        if stop and now>=stop then return nil end
        coroutine.yield()
      end
    end}
  c.co=coroutine.create(function() assert(loadfile("gps_setup.lua","t",env))(table.unpack(args)) end)
  return c
end
local m=add(40,{"1601","100","3201","","","","YES"},{"master"},{["startup"]="old",["startup.lua"]="older"})
local c2=add(41,{"YES"},{"join","40","2"})
local c3=add(42,{"YES"},{"join","40","3"})
local c4=add(43,{"YES"},{"join","40","4"})
for i=1,1000 do
  for _,c in pairs(comps)do if coroutine.status(c.co)~="dead" then local ok,e=coroutine.resume(c.co);assert(ok,e)end end
  now=now+.1
  if m.started and c2.started and c3.started and c4.started then break end
end
local exp={{1601,100,3201},{1613,100,3201},{1601,100,3213},{1601,160,3201}}
for i,c in ipairs({m,c2,c3,c4}) do
  assert(c.started and c.started[1]=="gps" and c.started[2]=="host")
  for j=1,3 do assert(tonumber(c.started[j+2])==exp[i][j]) end
  assert(c.files["startup.lua"]=="shell.run(\"gps\",\"host\",\""..exp[i][1].."\",\""..exp[i][2].."\",\""..exp[i][3].."\")\n")
end
assert(m.files["gps_previous_startup.bak"]=="old" and m.files["gps_previous_startup.lua.bak"]=="older")
assert(not m.files.startup)
print("PASS: master plus 3 joiners, exact coordinates, startup backups, GPS launch.")
-- Cancellation and invalid height must not touch startup.
local cancelled=add(80,{"1601","100","3201","","","","NO"},{"master"},{["startup.lua"]="untouched"})
local ok,e=coroutine.resume(cancelled.co);assert(ok,e);assert(cancelled.files["startup.lua"]=="untouched" and not cancelled.started)
local invalid=add(81,{"1601","220","3201","","","","YES"},{"master"},{["startup.lua"]="untouched"})
ok,e=coroutine.resume(invalid.co);assert(not ok and tostring(e):find("outside coordinate limits"));assert(invalid.files["startup.lua"]=="untouched")
print("PASS: cancellation and height validation.")
