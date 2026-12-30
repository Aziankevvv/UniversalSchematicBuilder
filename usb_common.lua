-- Universal Schematic Builder common library
local C={proto="universal.schematic.builder.v1"}
function C.hash(s)
 local h=0
 for i=1,#s do h=(h*131+s:byte(i))%2147483647 end
 return h
end
function C.read(path)
 local f=fs.open(path,"r"); if not f then return nil end
 local s=f.readAll(); f.close()
 local h,body=s:match("^(%d+)\n(.*)$")
 if not h or tonumber(h)~=C.hash(body) then return nil end
 local ok,v=pcall(textutils.unserialize,body)
 if ok and type(v)=="table" and type(v.seq)=="number" then return v end
end
function C.load(base)
 local a,b=C.read(base..".a"),C.read(base..".b")
 if a and b then return a.seq>=b.seq and a or b end
 if a or b then return a or b end
 if fs.exists(base..".a") or fs.exists(base..".b") then error("Both checkpoint copies invalid: "..base,0) end
 return nil
end
-- CC:Tweaked 1.89.2 rejects repeated table references, even acyclic ones.
-- Serialize an independent tree when a checkpoint contains shared values;
-- still reject genuine cycles rather than dropping checkpoint data.
function C.serialize(v)
 local ok,s=pcall(textutils.serialize,v)
 if ok then return s end
 if not tostring(s):find("Cannot serialize table with recursive entries",1,true)then error(s,0)end
 local stack={}
 local function copy(x)
  if type(x)~="table"then return x end
  assert(not stack[x],"Cyclic checkpoint; refusing unsafe save")
  stack[x]=true;local out={}
  for k,y in pairs(x)do out[copy(k)]=copy(y)end
  stack[x]=nil;return out
 end
 return textutils.serialize(copy(v))
end
function C.save(base,v)
 v.seq=(v.seq or 0)+1
 local dst=base..(v.seq%2==1 and ".a" or ".b")
 local s=C.serialize(v)
 local tmp=base..".tmp"
 local f=assert(fs.open(tmp,"w"),"Cannot write checkpoint")
 f.write(tostring(C.hash(s)).."\n"..s); f.close()
 assert(C.read(tmp),"Checkpoint verification failed")
 if fs.exists(dst) then fs.delete(dst) end
 fs.move(tmp,dst)
end
function C.modem()
 for _,side in ipairs({"left","right","top","bottom","front","back"}) do
  if peripheral.getType(side)=="modem" then
   local p=peripheral.wrap(side)
   if p.isWireless and p.isWireless() then rednet.open(side);return side end
  end
 end
 error("Attach a wireless or Ender modem",0)
end
function C.integer(n)
 n=tonumber(n); if n and n==math.floor(n) then return n end
end
function C.pos(p)
 if not p then return "unknown" end
 return ("%d %d %d"):format(p.x,p.y,p.z)
end
C.URL="https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/"
C.FUEL="minecraft:coal_block@0"
function C.bytes(p)
 local f=assert(fs.open(p,"rb"),"Cannot read "..p);local s=f.readAll();f.close();return s
end
function C.writeBytes(p,s)
 local f=assert(fs.open(p,"wb"),"Cannot write "..p)
 for i=1,#s,8192 do f.write(s:sub(i,i+8191));if i%32768==1 then sleep(0)end end
 f.close();assert(C.bytes(p)==s,"File verification failed")
end
function C.fetch(url)
 local h,e=http.get(url,nil,true);assert(h,"Download failed: "..tostring(e))
 local v=h.readAll();h.close();assert(type(v)=="string"and #v<=650000,"Download too large");return v
end
function C.key(i)
 if not i or type(i.name)~="string"or (i.nbtHash and i.nbtHash~="")then return nil end
 return i.name.."@"..tostring(i.damage or i.metadata or 0)
end
function C.list(n)
 local ok,t=pcall(peripheral.call,n,"list");assert(ok and type(t)=="table","Cannot list "..n);return t
end
function C.eq(a,b)return a and b and a.x==b.x and a.y==b.y and a.z==b.z end
function C.xyz(x,y,z)return {x=assert(C.integer(x),"Invalid X"),y=assert(C.integer(y),"Invalid Y"),z=assert(C.integer(z),"Invalid Z")}end
function C.gps()
 local x,y,z=gps.locate(5)
 assert(x,"GPS unavailable")
 local function round(n)local v=math.floor(n+.5);assert(math.abs(n-v)<=.20,"Uncertain GPS");return v end
 return C.xyz(round(x),round(y),round(z))
end
function C.profile()
 local ids={6944};for i=6946,6952 do ids[#ids+1]=i end
 for i=6954,6970 do ids[#ids+1]=i end
 for i=6972,7010 do ids[#ids+1]=i end
 return {host=6945,pocket=6953,ids=ids}
end
function C.parse(data)
 assert(type(data)=="string"and #data<=650000,"Plan exceeds 650 KB")
 local at=1
 local function line()
  local e=assert(data:find("\n",at,true),"Truncated plan header");assert(e-at<512,"Invalid header");local t=data:sub(at,e-1);at=e+1;return t
 end
 local version=line();assert(version=="USB1"or version=="USB2","Not a Universal Schematic Builder plan")
 local w,h,l,n,total=line():match("^(%d+) (%d+) (%d+) (%d+) (%d+)$")
 w,h,l,n,total=tonumber(w),tonumber(h),tonumber(l),tonumber(n),tonumber(total)
 assert(w and w>=1 and w<=4096 and h>=1 and h<=252 and l>=1 and l<=4096 and w*h*l<=32000000 and n>=1 and n<=65535 and total>=1 and total<=w*h*l,"Bad plan dimensions")
 local p={w=w,h=h,l=l,palette={},runs={},total=total,hash=C.hash(data),counts={},version=version}
 for i=1,n do
  local row=line();local a,b,c,d,e,q,mode
  if version=="USB2"then a,b,c,d,e,q,mode=row:match("^([%w_:./-]+) (%d+) ([%w_:./-]+) (%d+) (%d+) (%d+) ([%w_]+)$")
  else a,b,c,d,e=row:match("^([%w_:./-]+) (%d+) ([%w_:./-]+) (%d+) (%d+)$");q,mode=1,"block"end
  b,d,e,q=tonumber(b),tonumber(d),tonumber(e),tonumber(q)
  assert(a and b<=32767 and d<=15 and e>=1 and e<=64 and ((mode=="block"and q==1)or(mode=="double"and q==2 and (c=="minecraft:double_stone_slab"or c=="minecraft:double_wooden_slab"))or(mode=="leaf"and q==1 and (c=="minecraft:leaves"or c=="minecraft:leaves2"))or(mode=="gravity"and q==1 and (c=="minecraft:sand"or c=="minecraft:gravel"))),"Bad palette")
  p.palette[i]={item=a,meta=b,block=c,blockmeta=d,stack=e,key=a.."@"..b,qty=q,mode=mode}
 end
 assert((#data-at+1)%8==0,"Truncated block runs")
 local count,last,yz=0,-1,-1
 for i=at,#data,8 do
  local a,b,c,d,y,len,e,f=data:byte(i,i+7)
  local x,z,k=a*256+b,c*256+d,e*256+f
  assert(x+len<=w and z<l and y<h and len>0 and p.palette[k],"Invalid run")
  local row=y*l+z
  assert(row>yz or(row==yz and x>last),"Overlapping/unsorted runs")
  yz=row;last=x+len-1
  p.runs[#p.runs+1]={x=x,y=y,z=z,n=len,k=k};count=count+len
  local key=p.palette[k].key;p.counts[key]=(p.counts[key]or 0)+len*p.palette[k].qty
  if #p.runs%2048==0 then sleep(0)end
 end
 assert(count==total,"Block count mismatch")
 return p
end
function C.dim(p,rot)
 if rot==90 or rot==270 then return p.l,p.h,p.w end
 return p.w,p.h,p.l
end
function C.transform(p,place,x,y,z)
 if place.mirror then x=p.w-1-x end
 local r=place.rot
 if r==90 then x,z=p.l-1-z,x
 elseif r==180 then x,z=p.w-1-x,p.l-1-z
 elseif r==270 then x,z=z,p.w-1-x end
 return x+place.x,y+place.y,z+place.z
end
function C.stacks(need,pal)
 local counts,limits={},{}
 for k,n in pairs(need)do local p=pal[k];counts[p.key]=(counts[p.key]or 0)+n;limits[p.key]=math.min(limits[p.key]or p.stack,p.stack)end
 local slots=0;for k,n in pairs(counts)do slots=slots+math.ceil(n/limits[k])end;return slots
end
-- Stable, disjoint row strips by actual world chunk. Split bottom-up into
-- inventory-sized batches, never allow two workers to own the same strip.
function C.plan(p,place)
 assert(place.rot==0 or place.rot==90 or place.rot==180 or place.rot==270,"Invalid rotation")
 assert(place.y>=1 and place.y+p.h+2<=255,"Leave three blocks of air above the building")
 local stripes,order={},{}
 for j,r in ipairs(p.runs)do
  for i=0,r.n-1 do
   local x,y,z=C.transform(p,place,r.x+i,r.y,r.z)
   local cx,cz=math.floor(x/16),math.floor(z/16)
   local key=cx..":"..cz..":"..x
   local s=stripes[key]
   if not s then s={x=x,cx=cx,cz=cz,cols={},key=key};stripes[key]=s;order[#order+1]=s end
   local col=s.cols[z]or {};s.cols[z]=col;col[#col+1]={y=y,k=r.k}
  end
  if j%1024==0 then sleep(0)end
 end
 table.sort(order,function(a,b)
  local ax,az=math.floor(a.cx/5),math.floor(a.cz/5);local bx,bz=math.floor(b.cx/5),math.floor(b.cz/5)
  if az~=bz then return az<bz end;if ax~=bx then return ax<bx end
  if a.cz~=b.cz then return a.cz<b.cz end;if a.cx~=b.cx then return a.cx<b.cx end;return a.x<b.x
 end)
 local tasks,windows={},{}
 for si,s in ipairs(order)do
  if si%64==0 then sleep(0)end
  local window=math.floor(s.cx/5)..":"..math.floor(s.cz/5)
  local key,cur,need=s.key,{},{}
  local function flush()
   if #cur==0 then return end
   local t={id=#tasks+1,strip=key,window=window,points=cur,need=need}
   tasks[#tasks+1]=t;cur={};need={}
   if windows[#windows]~=window then windows[#windows+1]=window end
  end
  for z=s.cz*16,s.cz*16+15 do
   local col=s.cols[z]or {}
   if place.repair and #col>0 then
    -- A repair task owns the entire column, including every planned roof
    -- block it might need to open and restore. Leave room for salvage.
    local colneed={}
    for _,b in ipairs(col)do colneed[b.k]=(colneed[b.k]or 0)+(p.palette[b.k].qty or 1) end
    assert(C.stacks(colneed,p.palette)<=10,"Repair column needs more than 10 material stacks")
    local combined={};for k,n in pairs(need)do combined[k]=n end
    for k,n in pairs(colneed)do combined[k]=(combined[k]or 0)+n end
    if C.stacks(combined,p.palette)>10 or #cur+#col>960 then flush();combined=colneed end
    need=combined
    for _,b in ipairs(col)do cur[#cur+1]={x=s.x,y=b.y,z=z,k=b.k}end
   else
    for _,b in ipairs(col)do
     local q=(p.palette[b.k].qty or 1)
     need[b.k]=(need[b.k]or 0)+q
     if C.stacks(need,p.palette)>15 or #cur>=960 then
      need[b.k]=need[b.k]-q;if need[b.k]==0 then need[b.k]=nil end
      flush();need[b.k]=q
     end
     cur[#cur+1]={x=s.x,y=b.y,z=z,k=b.k}
    end
   end
  end
  flush()
 end
 local sum=0;for _,t in ipairs(tasks)do sum=sum+#t.points end;assert(sum==p.total)
 return tasks,windows
end
function C.manifest(task,p,pfuel)
 local amounts,lim={},{}
 for k,n in pairs(task.need)do local i=p.palette[k];amounts[i.key]=(amounts[i.key]or 0)+n;lim[i.key]=math.min(lim[i.key]or i.stack,i.stack)end
 local keys={};for k in pairs(amounts)do keys[#keys+1]=k end;table.sort(keys)
 local slots={};for _,k in ipairs(keys)do local n=amounts[k];while n>0 do local q=math.min(n,lim[k]);slots[#slots+1]={key=k,count=q};n=n-q end end
 assert(#slots<=15,"Too many material slots")
 if pfuel>0 then assert(pfuel<=64,"Fuel request exceeds a stack");slots[#slots+1]={key=C.FUEL,count=pfuel}end
 return slots,amounts
end
-- Shortest safe route in an exclusive X strip (one chunk of Z columns).
-- Unknown cells are optimistic; the caller checks each actual movement and
-- replans after observing a real obstruction. No block is removed by routing.
-- A nil goalZ means reach the requested altitude anywhere in the strip.
function C.localPath(sy,sz,gy,gz,minY,maxY,minZ,maxZ,blocked)
 local function inside(y,z)return y>=minY and y<=maxY and z>=minZ and z<=maxZ end
 if not inside(sy,sz)or gy<minY or gy>maxY or(gz and not inside(gy,gz))then return nil end
 if gz and (gy~=sy or gz~=sz)and blocked(gy,gz)then return nil end
 local width=maxZ-minZ+1
 local function id(y,z)return (y-minY)*width+z-minZ end
 local function coords(k)return math.floor(k/width)+minY,k%width+minZ end
 local function score(y,z)return math.abs(y-gy)+(gz and math.abs(z-gz)or 0)end
 local start=id(sy,sz);local g={[start]=0};local parent={};local heap={}
 local function less(a,b)return a.f<b.f or(a.f==b.f and a.g>b.g)end
 local function push(v)
  local i=#heap+1;heap[i]=v
  while i>1 do local p=math.floor(i/2);if not less(v,heap[p])then break end;heap[i]=heap[p];i=p;heap[i]=v end
 end
 local function pop()
  local a=heap[1];local last=table.remove(heap)
  if #heap>0 then
   local i=1;heap[1]=last
   while i*2<=#heap do
    local child=i*2;if child+1<=#heap and less(heap[child+1],heap[child])then child=child+1 end
    if not less(heap[child],last)then break end
    heap[i]=heap[child];i=child;heap[i]=last
   end
  end
  return a
 end
 push({key=start,g=0,f=score(sy,sz)})
 local steps={{0,1},{0,-1},{1,0},{-1,0}}
 while #heap>0 do
  local q=pop()
  if g[q.key]==q.g then
   local y,z=coords(q.key)
   if y==gy and(not gz or z==gz)then
    local rev={};local k=q.key
    while k~=start do local yy,zz=coords(k);rev[#rev+1]={y=yy,z=zz};k=parent[k]end
    local out={};for i=#rev,1,-1 do out[#out+1]=rev[i]end;return out
   end
   for _,d in ipairs(steps)do
    local yy,zz=y+d[1],z+d[2]
    if inside(yy,zz)and not blocked(yy,zz)then
     local k=id(yy,zz);local v=q.g+1
     if g[k]==nil or v<g[k]then g[k]=v;parent[k]=q.key;push({key=k,g=v,f=v+score(yy,zz)})end
    end
   end
  end
 end
 return nil
end
function C.budget(task,park,dock,cruise)
 local first=task.points[1];local last=task.points[#task.points]
 local function hd(a,b)return math.abs(a.x-b.x)+math.abs(a.z-b.z)end
 -- Horizontal flight to dock, build, back to dock and park; conservative
 -- vertical visits and extra heading probes. Each distinct column reserves a
 -- full ascent/descent, even if consecutive columns can be reached sooner.
 local y=2*cruise-park.y-dock.y
 local n=y*2+2*hd(park,dock)+2*hd(dock,first)+hd(first,last)+100
 local px,pz
 for _,b in ipairs(task.points)do
  if px~=b.x or pz~=b.z then n=n+2*(cruise-b.y)+10;px,pz=b.x,b.z end
 end
 return math.ceil(n)
end
return C
