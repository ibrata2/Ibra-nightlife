local M=assert(loadfile('scripts/ibra-nightlife/ibra_wallet.lua'))()
local function copy(t) if type(t)~='table' then return t end;local r={};for k,v in pairs(t)do r[k]=copy(v)end;return r end
math.randomseed(123)
local now=100
local safe=true;local emitted={};local handler;local saved;local failSave=false;local calls=0
local fake={
 on=function(name,fn)assert(name=='ibra-nightlife:wallet-result');handler=fn end,
 emit=function(name,payload)assert(name=='ibra-nightlife:wallet-request');emitted[#emitted+1]=payload;return true end
}
local function opts()return {clock=function()return now end,safe=function()return safe end,notify=function()end,refresh=function()end}end
local function base()
 return {balance=320225,earned=225,spent=180000,visits=3,wallet=M.restore(nil),venues={
  club={owned=true,enabled=true,income=225,visits=3},
  bar={owned=false,enabled=false,income=0,visits=0}
 }}
end
local function client(state)
 return M.new(fake,state,function()calls=calls+1;if failSave then return false end;saved=copy(state);return true end,opts())
end
local function parse(payload)
 local id,delta=payload:match('^v1|([%w_-]+)|(-?%d+)$');assert(id);return id,tonumber(delta)
end
local function reply(id,delta,status,before,after)handler('ibra-nightlife:wallet-result',{id=id,delta=delta,status=status,before=before,after=after})end
local s=base();local w=client(s)
assert(not w:linked() and s.balance==320225 and s.venues.club.owned and not s.venues.bar.owned)
assert(w:enable() and w:linked());assert(s.wallet.mode=='linked' and saved.wallet.mode=='linked')
local probe,d=parse(emitted[#emitted]);assert(d==0);assert(not w:buy('bar',65000,true));assert(not w:earn('club',75))
assert(s.balance==320225 and s.earned==225 and s.spent==180000 and #emitted==1)
reply(probe,0,'balance',100000,-1);assert(w:ready() and w.balance==100000)
assert(w:buy('bar',65000,true));local buy,delta=parse(emitted[#emitted]);assert(delta==-65000 and saved.wallet.pending.id==buy)
assert(not s.venues.bar.owned and s.spent==180000 and s.balance==320225 and not w:buy('bar',65000,true))
reply(buy,delta,'pending',100000,-1);assert(not s.venues.bar.owned)
now=now+7000;w:tick();assert(select(1,parse(emitted[#emitted]))==buy)
reply(buy,delta,'applied',100000,35000);assert(s.venues.bar.owned and s.venues.bar.enabled and s.spent==245000 and s.wallet.linkedSpent==65000 and s.balance==320225 and not s.wallet.pending)
reply(buy,delta,'applied',100000,35000);assert(s.spent==245000 and s.wallet.linkedSpent==65000)
assert(w:earn('club',75));local receipt,credit=parse(emitted[#emitted]);assert(credit==75 and saved.wallet.pending.id==receipt)
-- Restart/reload before the bridge result: existing durable ID is used, no new transaction.
local r=copy(saved);r.wallet=M.restore(r.wallet);local rw=client(r);now=now+7000;rw:tick();assert(select(1,parse(emitted[#emitted]))==receipt)
reply(receipt,75,'applied',35000,35075);assert(r.earned==300 and r.venues.club.income==300 and r.visits==4 and r.venues.club.visits==4 and r.wallet.linkedEarned==75 and r.balance==320225)
reply(receipt,75,'applied',35000,35075);assert(r.earned==300 and r.visits==4)
assert(rw:freeVisit('club') and r.earned==300 and r.visits==5)
-- Bridge absent or stale: no new payments, no independent-ledger fallback.
now=now+15000;rw:tick();assert(not rw:ready() and not rw:earn('club',75))
assert(r.earned==300 and r.balance==320225)
local probe2=parse(emitted[#emitted]);reply(probe2,0,'balance',35075,-1)
-- Pause during missions / death, no emit.
safe=false;assert(not rw:earn('club',75));safe=true
assert(rw:earn('club',25));local amb=parse(emitted[#emitted]);reply(amb,25,'ambiguous',35075,35080);assert(r.wallet.lock and r.wallet.pending.id==amb and not rw:earn('club',75));assert(r.earned==300)
-- Save refusal before emitting must not request mutation or touch ledger.
local t=base();local tw=client(t);assert(tw:enable());local p=parse(emitted[#emitted]);reply(p,0,'balance',100000,-1)
local n=#emitted;failSave=true;assert(not tw:buy('bar',65000,true) and #emitted==n and not t.wallet.pending and not t.venues.bar.owned and t.spent==180000);failSave=false
-- Fail-closed invalid migrated state; no silent legacy mode.
assert(M.restore(false).mode=='linked' and M.restore(false).lock)
print('PASS: wallet client opt-in, unavailable/stale bridge, legacy ownership and balance preserved, durable IDs, reload, duplicate result, verified buy/open, free visit, mission pause, ambiguous lock, save refusal')
