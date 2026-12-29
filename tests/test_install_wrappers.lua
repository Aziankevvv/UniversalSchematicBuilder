local function test(file,mode,...)
 local got
 local E=setmetatable({},{__index=_G})
 E.shell={run=function(...)got={...};return true end}
 E.http={get=function(url,headers,binary)
  assert(url:match("usb_install%.lua$") and binary)
  return {readAll=function()return 'shell.run("probe",...)' end,close=function()end}
 end}
 assert(loadfile(file,"t",E))(...)
 assert(got and got[1]=="probe" and got[2]=="host" and got[3]==mode)
 if select("#",...)>0 then assert(got[4]==select(1,...)) else assert(got[4]==nil) end
end
test("install_new.lua","new")
test("install_new.lua","new","SWITCH")
test("install_eclipse.lua","eclipse")
test("install_eclipse.lua","eclipse","SWITCH")
print("PASS: both wrappers keep shell environment and forward setup mode and SWITCH.")
