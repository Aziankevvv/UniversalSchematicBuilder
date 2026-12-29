STORAGE_TEST=true;sleep=function()end
fs={exists=function()return false end}
local s=assert(loadfile('storage.lua'))()
local mk1='projecte:condenser_1';local mk2='projecte:condenser_2';local mk3='projecte:condenser_3'
local inv={
 [mk1]={[1]={name='minecraft:snow',damage=0,count=1},[2]={name='minecraft:snow',damage=0,count=6},[3]={name='minecraft:snowball',damage=0,count=64}},
 [mk2]={[1]={name='minecraft:log',damage=0,count=64},[43]={name='minecraft:planks',damage=0,count=7}},
 [mk3]={[43]={name='minecraft:iron_ingot',damage=0,count=32}},
 stock={[1]={name='minecraft:snowball',damage=0,count=64},[2]={name='minecraft:log',damage=0,count=64}},
 out={}
}
local calls=0
peripheral={isPresent=function(n)return inv[n]~=nil end,call=function(n,m,...)
 if m=='list'then return inv[n]elseif m=='getItemMeta'then return {maxCount=64,ores={}}else calls=calls+1;error('unexpected movement '..m)end
end}
local cfg={stores={'stock',mk1,mk2,mk3},workBuffer='stock',output='out',workers={},condenserSources={[mk1]={size=91,item='minecraft:snow@0'},[mk2]={size=84},[mk3]={size=84,item='test:plate@0'}}}
local recipes={
 ['minecraft:snow@0']={{count=1,grid={[1]={'minecraft:snowball@0'},[2]={'minecraft:snowball@0'},[4]={'minecraft:snowball@0'},[5]={'minecraft:snowball@0'}}}},
 ['minecraft:planks@0']={{count=4,grid={{'minecraft:log@0'}}}},
 ['test:plate@0']={{count=1,grid={{'minecraft:log@0'}}}},
 ['test:snow_item@0']={{count=1,grid={{'minecraft:snow@0'}}}}
}
s.setConfig(cfg,recipes,{})
local snap=s.snapshot(false)
assert(snap.counts['minecraft:snow@0']==6,'MK1 template slot counted')
assert(snap.counts['minecraft:snowball@0']==64,'MK1 input counted')
assert(snap.counts['minecraft:log@0']==64,'MK2 input counted')
assert(snap.counts['minecraft:planks@0']==7 and not snap.counts['minecraft:iron_ingot@0'],'MK2 explicit target exclusion failed')
local cond=s.materialPrep.condenserTargets(snap)
assert(cond['minecraft:snow@0']and cond['minecraft:planks@0']and cond['test:plate@0']and not cond['minecraft:iron_ingot@0'])
local req={['minecraft:snow@0']=20,['minecraft:planks@0']=9,['test:plate@0']=10,['test:snow_item@0']=1}
local ops,target,missing=s.materialPrep.plan(req,snap,nil,true,cond)
assert(#ops==0 and target['minecraft:snow@0'].wait and target['minecraft:planks@0'].wait and target['test:plate@0'].wait)
assert(missing['test:snow_item@0'],'crafted condenser target as intermediate')
-- Plan only, and PREPARE when only unavailable/condensers remain: no worker required.
local res=s.materialPrep.run(req,'PREPARE',function()end)
assert(res.missing==27 and res.planned==0 and calls==0)
-- Verify the temporary recipe filter is restored after planning.
local rawOps=s.materialPrep.plan({['minecraft:snow@0']=20},snap,nil,true,{})
assert(#rawOps==1 and rawOps[1].out=='minecraft:snow@0')
print('PASS: MK1 slot 1 protected; MK2 output-only/explicit target; WAIT CONDENSER; no crafting a condenser product as a target or dependency; no movement when only missing condenser output or dependencies.')
