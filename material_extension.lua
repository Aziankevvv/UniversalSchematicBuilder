-- Dedicated building-material preparation extension for the pinned CC-ME host.
-- Loaded into the existing storage scheduler's lexical scope by material_install.lua.
local materialPrep=(function()
  local M={}
  local MAX_MANIFEST=131072
  local MAX_SCHEMATIC=650000
  local MAX_COUNT=100000000
  local MAX_TYPES=1024
  local function parse(source)
    if type(source)~="string" or #source>MAX_MANIFEST then fail("Material list too large (max 128 KiB).") end
    local lineNo,count=0,0
    local required={}
    for line in (source.."\n"):gmatch("(.-)\n") do
      lineNo=lineNo+1;line=line:gsub("\r$","")
      if lineNo==1 then
        if line~="USB-MATERIALS1" then fail("Invalid manifest header; expected USB-MATERIALS1") end
      elseif line~="" then
        local item,dmg,n=line:match("^([%w_.%-]+:[%w_./%-]+)@(%d+) +(%d+)$")
        dmg,n=tonumber(dmg),tonumber(n)
        if not item or #item>160 or not dmg or dmg>32767 or not n or n<1 or n>MAX_COUNT or n~=math.floor(n) then
          fail("Invalid manifest line "..lineNo)
        end
        local k=item.."@"..dmg
        if required[k] then fail("Duplicate material on line "..lineNo..": "..k) end
        required[k]=n;count=count+n
        if count>MAX_COUNT then fail("Material list exceeds 100 million items.") end
      end
    end
    local keys=sorted(required)
    if #keys==0 or #keys>MAX_TYPES then fail("Material list must contain 1-"..MAX_TYPES.." item types.") end
    return required,keys
  end
  M.parse=parse
  local function readSource(path)
    if type(path)~="string" or path=="" then fail("Usage: storage materials FILE_OR_RAW_GITHUB_URL PLAN|PREPARE") end
    local schematic=path:lower():sub(-10)==".schematic"
    local cap=schematic and MAX_SCHEMATIC or MAX_MANIFEST
    local h,why
    if path:match("^https://") then
      if not path:match("^https://raw%.githubusercontent%.com/[%w_.%-]+/[%w_.%-]+/[^%s%?#]+$") then
        fail("Use a direct raw.githubusercontent.com link (no redirects/query).")
      end
      if not http then fail("HTTP API unavailable; copy the manifest to this computer first.") end
      h,why=http.get(path,nil,true)
      if not h then fail("Download failed: "..tostring(why)) end
    else
      if not fs.exists(path) or fs.isDir(path) then fail("Material file not found: "..path) end
      if fs.getSize and fs.getSize(path)>cap then fail("Material file exceeds size limit.") end
      h=assert(fs.open(path,"rb"),"Cannot open material file")
    end
    local data=h.readAll();h.close()
    if type(data)~="string" or #data>cap then fail("Material file exceeds size limit.") end
    if schematic then
      if not fs.exists("usb_materials.lua") or not fs.exists("usb_import.lua") then fail("Install the schematic material reader first, or use a manifest.") end
      local mod=dofile("usb_materials.lua")
      if type(mod)~="table" or type(mod.list)~="function" then fail("Invalid schematic material reader.") end
      local manifest,report=mod.list(data)
      if report then print(type(report)=="string" and report or "Schematic material counts extracted. See reader output for details.") end
      data=manifest
    end
    return parse(data)
  end
  M.readSource=readSource
  local function cloneCounts(c)
    local r={} for k,n in pairs(c) do r[k]=n end return r
  end
  -- Never craft explicitly configured condenser products, including as recipe
  -- ingredients. MK2 target is explicit if configured; otherwise use only
  -- actual output-slot items seen by the normal filtered snapshot.
  local function condenserTargets(snap)
    local t,active={},{};for _,name in ipairs(cfg.stores or {})do active[name]=true end
    for name,rule in pairs(cfg.condenserSources or {})do
      if active[name] and isCondenser(name) and type(rule)=="table" then
        if type(rule.item)=="string" and rule.item:match("^[%w_:%./%-]+@%d+$") then t[rule.item]=true
        elseif rule.size==84 then
          for k,locations in pairs(snap.loc or {})do
            for _,loc in ipairs(locations)do if loc.ch==name and type(loc.slot)=="number"and loc.slot>=43 and loc.slot<=84 then t[k]=true;break end end
          end
        end
      end
    end
    return t
  end
  M.condenserTargets=condenserTargets
  local function plan(required,snap,progress,canCount,condenser)
    progress=progress or function()end
    if type(required)~="table" then fail("Invalid requirements") end
    condenser=condenser or {}
    local allowed,allRecipes=recipes,recipes
    if next(condenser) then
      allowed={};for k,v in pairs(recipes)do if not condenser[k]then allowed[k]=v end end
    end
    local function planOne(k,need,virtual)
      recipes=allowed
      local ok,a,b,c=pcall(makePlan,k,need,false,virtual,progress)
      recipes=allRecipes
      if not ok then fail(tostring(a))end
      return a,b,c
    end
    local keys=sorted(required)
    if #keys<1 or #keys>MAX_TYPES then fail("Invalid number of materials") end
    local virtual={};for k,v in pairs(snap) do virtual[k]=v end
    virtual.counts=cloneCounts(snap.counts);virtual.lpCounts={}
    local target,plan,missing,allRounds={},{},{},0
    local sum=0
    -- Preserve existing final products for *every* target before recursively
    -- planning anything. A failed future target cannot accidentally lose stock
    -- to an earlier recipe. Extra products of planned recipes may still be used.
    for _,k in ipairs(keys) do
      local n=required[k]
      if type(n)~="number" or n<1 or n~=math.floor(n) or n>MAX_COUNT then fail("Invalid required quantity for "..k) end
      sum=sum+n;if sum>MAX_COUNT then fail("Material list exceeds 100 million items.") end
      local keep=math.min(n,math.max(0,virtual.counts[k] or 0))
      target[k]={have=keep,need=n-keep}
      virtual.counts[k]=(virtual.counts[k] or 0)-keep
    end
    for i,k in ipairs(keys) do
      local q=target[k];local need=q.need
      if need>0 and condenser[k] then
        q.wait=true;q.error="WAIT CONDENSER: "..need.." more from configured ProjectE output";missing[k]=q.error
      elseif need>0 then
        progress("Planning material "..i.."/"..#keys..": "..k.." ("..need.." missing)")
        local ops,why,after=planOne(k,need,virtual)
        local rounds=0
        if ops then
          for _,op in ipairs(ops)do
            if op.fetch then why="Direct storage only (LP request forbidden).";ops=nil;break end
            if counted(op) and canCount==false then why="Needs a counted-recipe Crafty Turtle.";ops=nil;break end
            rounds=rounds+op.rounds
          end
        end
        if ops and (#plan+#ops>12000 or allRounds+rounds>100000000) then
          why="Safe plan size exceeded. Prepare a smaller manifest.";ops=nil
        end
        if ops then
          for _,op in ipairs(ops) do plan[#plan+1]=op end
          allRounds=allRounds+rounds;virtual.counts=after;q.planned=need
        else
          q.error=tostring(why or "No usable recipe");if next(condenser)then q.error=q.error.." (configured condenser targets are not crafted)"end;missing[k]=q.error
        end
      end
    end
    -- The scheduler allocates actual ingredients against physical stock. The
    -- virtual reservation above proves aggregate final quantities remain.
    planDependencies(plan,snap.counts)
    return plan,target,missing,allRounds
  end
  M.plan=plan
  local function report(required,snap,title,condenser)
    condenser=condenser or {}
    local missing,ready=0,0
    print(title)
    for _,k in ipairs(sorted(required)) do
      local have=snap.counts[k] or 0;local n=required[k];local short=math.max(0,n-have)
      print(k.."  "..have.."/"..n.."  "..(short==0 and "READY" or ((condenser[k] and "WAIT CONDENSER "or "MISSING ")..short)))
      if short>0 then missing=missing+short else ready=ready+1 end
    end
    print("Ready types: "..ready.."/"..#sorted(required).."; missing items: "..missing)
    return missing
  end
  M.report=report
  local function sameCounts(a,b)
    for k,n in pairs(a)do if n~=(b[k] or 0)then return false end end
    for k,n in pairs(b)do if n~=(a[k] or 0)then return false end end
    return true
  end
  function M.run(required,mode,progress)
    progress=progress or status
    if cfg.lp then fail("Material preparation requires direct wired storage (no LP requests).") end
    if fs.exists(LP_PENDING) then fail("Resolve the pending LP request before preparing materials.") end
    if mode~="PLAN" and mode~="PREPARE" then fail("Choose PLAN (read only) or PREPARE (craft missing items).") end
    local snap=snapshot(false)
    local condenser=condenserTargets(snap)
    local short=report(required,snap,"CURRENT MATERIAL STOCK",condenser)
    if short==0 then print("ALL MATERIALS READY; no crafting needed.");return {missing=0,complete=true,planned=0} end
    local w=nil;local canCount=nil
    local ops,target,missing,rounds=plan(required,snap,progress,canCount,condenser)
    if mode=="PREPARE" and #ops>0 then
      w=onlineWorkers();canCount=false;for _,worker in ipairs(w) do if worker.counted then canCount=true;break end end
      local needsCounted=false;for _,op in ipairs(ops)do if counted(op)then needsCounted=true;break end end
      if needsCounted and not canCount then ops,target,missing,rounds=plan(required,snap,progress,canCount,condenser)end
    end
    print("PREPARATION PLAN: "..#ops.." recipe stages, "..rounds.." crafting operations.")
    for _,k in ipairs(sorted(required))do
      local q=target[k]
      if q.wait then print(k..": "..q.error)
      elseif q.error then print("UNAVAILABLE "..k..": "..q.error)
      elseif q.planned then print("PREPARE "..q.planned.." x "..k) end
    end
    if mode=="PLAN" then
      print("PLAN ONLY: Nothing moved or crafted.")
      return {missing=short,complete=false,planned=#ops,unavailable=missing}
    end
    if #ops==0 then print("No missing material can currently be crafted. Supply unavailable inputs or wait for condensers.");return {missing=short,complete=false,planned=0,unavailable=missing} end
    print("Crafted results stay in shared intermediate stock; no output-chest delivery.")
    print("Missing material units correspond to at least "..math.ceil(short/64).." stacks if every item stacks to 64; check buffer space.")
    if next(missing)then print("PARTIAL PREPARATION: some materials require additional stock or condenser production.") end
    print("Pause the builder and all other machines using this stock. Empty Crafty Turtles required.")
    write("Type YES to begin preparing missing materials: ")
    if read()~="YES"then print("Cancelled. Nothing moved or crafted.");return {cancelled=true,missing=short,planned=#ops} end
    local fresh=snapshot(false)
    if not sameCounts(snap.counts,fresh.counts) then
      for k,n in pairs(snap.counts) do if (fresh.counts[k] or 0)<n then fail("Stock decreased since review; pause other users and rerun PREPARE.") end end
      print("Additional stock arrived; recalculating shortages before crafting.")
      ops,target,missing,rounds=plan(required,fresh,progress,canCount,condenserTargets(fresh))
      print("Revised: "..#ops.." recipe stages, "..rounds.." crafting operations.")
    end
    local ok,err=pcall(function()runParallelPlan(ops,fresh,w,progress)end)
    -- Never auto-retry a failed or uncertain craft. Re-read stock even when
    -- execution fails. Remainders/uncertain results stay in output or workers.
    local afterOK,after=pcall(snapshot,false)
    local remain=short
    if afterOK then remain=report(required,after,"VERIFIED MATERIAL STOCK AFTER PREPARATION",condenserTargets(after))
    else print("Could not verify final stock: "..tostring(after)) end
    if not ok then fail("Preparation stopped: "..tostring(err)..". Inspect workers/output before retrying.") end
    if not afterOK then fail("Final stock not verified. Check connected inventories before starting build.") end
    if remain==0 then print("ALL MATERIALS READY. Registration of shared stock on builder host is still required.")
    else print("INCOMPLETE MATERIAL STOCK. Supply missing quantities or wait for condensers; do not begin full build yet.") end
    return {missing=remain,complete=remain==0,planned=#ops,unavailable=missing}
  end
  function M.command(path,mode)
    mode=(mode or "PLAN"):upper()
    if mode~="PLAN" and mode~="PREPARE" then fail("Usage: storage materials FILE_OR_RAW_GITHUB_URL PLAN|PREPARE") end
    local required=readSource(path)
    return M.run(required,mode,status)
  end
  return M
end)()
