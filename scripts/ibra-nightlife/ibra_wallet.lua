-- Optional story wallet client for the isolated review-only IbraNightlifeWallet.asi.
-- No cash native or game file writes. Existing independent account is historical in linked mode.
local M={}
local Wallet={}; Wallet.__index=Wallet
local REQUEST='ibra-nightlife:wallet-request'
local REPLY='ibra-nightlife:wallet-result'
local function integer(n,lo,hi)
 return type(n)=='number' and n==n and n%1==0 and n>=lo and n<=hi
end
local function validId(s)
 return type(s)=='string' and #s>0 and #s<=64 and s:match('^[%w_-]+$')~=nil
end
local function copy(t)
 if type(t)~='table' then return t end
 local r={}; for k,v in pairs(t) do r[k]=copy(v) end; return r
end
local function save(w)
 local ok,result=pcall(w.save)
 if not ok or result~=true then w.storageFault=true; w.available=false; return false end
 return true
end
local function bounded(n) return integer(n,0,1000000000) and n or 0 end
local function validPending(p)
 return type(p)=='table' and validId(p.id) and validId(p.venue) and
  (p.kind=='buy' or p.kind=='earn') and integer(p.delta,-1000000,10000) and
  ((p.kind=='buy' and p.delta<0) or (p.kind=='earn' and p.delta>0))
end
function M.restore(raw)
 if raw==nil then return {mode='legacy',seq=0,linkedEarned=0,linkedSpent=0} end
 if type(raw)~='table' or (raw.mode~='linked' and raw.mode~='legacy') or
  not integer(raw.seq,0,999999999) or (raw.ns~=nil and not validId(raw.ns)) or
  (raw.pending~=nil and not validPending(raw.pending)) or
  (raw.mode=='linked' and not validId(raw.ns)) or
  (raw.mode=='legacy' and raw.pending~=nil) then
  return {mode='linked',seq=0,linkedEarned=0,linkedSpent=0,lock='invalid-storage',quarantine=copy(raw)}
 end
 return {mode=raw.mode,seq=raw.seq,ns=raw.ns,linkedEarned=bounded(raw.linkedEarned),
  linkedSpent=bounded(raw.linkedSpent),pending=copy(raw.pending),lock=raw.lock,
  quarantine=copy(raw.quarantine)}
end
function M.new(vh,state,saver,opts)
 local self=setmetatable({vh=vh,state=state,save=saver,opts=opts,
  available=false,balance=nil,lastSeen=-100000,lastSent=-100000,storageFault=false},Wallet)
 self.ledger=state.wallet
 if not self.ledger then self.ledger=M.restore(nil);state.wallet=self.ledger end
 if type(vh.on)=='function' then vh.on(REPLY,function(_,r)self:onReply(r)end) end
 return self
end
function Wallet:now() return self.opts.clock() end
function Wallet:changed() if self.opts.refresh then self.opts.refresh() end end
function Wallet:notify(s) if self.opts.notify then self.opts.notify(s) end end
function Wallet:linked() return self.ledger.mode=='linked' end
function Wallet:locked() return self.ledger.lock~=nil or self.storageFault end
function Wallet:ready()
 return self:linked() and not self:locked() and self.available and
  self:now()-self.lastSeen<=12000 and self.opts.safe()
end
function Wallet:status()
 if not self:linked() then return 'independent (legacy)' end
 if self:locked() then return 'locked / manual reconciliation' end
 if self.ledger.pending then return 'pending wallet transaction' end
 if not self:ready() then return 'bridge unavailable; payments paused' end
 return 'story wallet: $'..tostring(self.balance)
end
function Wallet:send(id,delta)
 if type(self.vh.emit)~='function' then self.available=false;return false end
 self.lastSent=self:now()
 local ok,result=pcall(self.vh.emit,REQUEST,'v1|'..id..'|'..tostring(delta))
 if not ok or result~=true then self.available=false;return false end
 return true
end
function Wallet:probe()
 if not self:linked() or self:locked() or not self.opts.safe() then return false end
 if self.ledger.pending then return false end
 self.probeId='probe_'..self.ledger.ns
 return self:send(self.probeId,0)
end
function Wallet:enable()
 if self:linked() then return self:probe() end
 -- Explicit opt-in only; no debit/credit and no historical cash migration.
 local old=copy(self.ledger)
 self.ledger.mode='linked'
 self.ledger.ns=string.format('%08x%08x%08x',math.random(0,0x7fffffff),math.random(0,0x7fffffff),math.floor(self:now())%0x7fffffff)
 if not save(self) then self.state.wallet=old;self.ledger=old;return false end
 self.available=false;self.balance=nil
 self:probe();self:changed();return true
end
function Wallet:tick()
 if not self:linked() or self:locked() then return end
 local now=self:now()
 if now-self.lastSeen>12000 then self.available=false end
 if not self.opts.safe() or now-self.lastSent<5000 then return end
 local p=self.ledger.pending
 if p then self:send(p.id,p.delta); return end -- same durable ID; never a new ID
 self:probe()
end
function Wallet:request(kind,v,amount,openAfter)
 if not self:ready() or self.ledger.pending or not validId(v) then return false end
 if not integer(amount,1,kind=='buy' and 1000000 or 10000) then return false end
 if kind~='buy' and kind~='earn' then return false end
 local s=self.state.venues[v];if not s then return false end
 if (kind=='buy' and s.owned) or (kind=='earn' and not s.owned) then return false end
 if kind=='buy' and self.balance<amount then self:notify('رصيد اللعبة غير كافٍ / insufficient story money');return false end
 local seq=self.ledger.seq+1;if seq>999999999 then return false end
 local id=self.ledger.ns..'_'..seq..'_'..kind..'_'..v
 if not validId(id) then return false end
 local p={id=id,venue=v,kind=kind,delta=kind=='buy' and -amount or amount,openAfter=openAfter==true}
 self.ledger.seq=seq;self.ledger.pending=p
 if not save(self) then self.ledger.seq=seq-1;self.ledger.pending=nil;return false end
 -- Pending persisted first. If emit fails or reply is lost, retry the exact same ID.
 self:send(id,p.delta);self:changed();return true
end
function Wallet:buy(v,amount,openAfter) return self:request('buy',v,amount,openAfter) end
function Wallet:earn(v,amount) return self:request('earn',v,amount,false) end
function Wallet:freeVisit(v)
 if not self:ready() or self.ledger.pending then return false end
 local s=self.state.venues[v];if not s or not s.owned then return false end
 local prior,visits=s.visits,self.state.visits;s.visits=prior+1;self.state.visits=visits+1
 if not save(self) then s.visits=prior;self.state.visits=visits;return false end
 self:changed();return true
end
function Wallet:lock(reason)
 self.ledger.lock=reason;self.available=false;save(self)
 self:notify('IBRA Wallet: عملية غير مؤكدة، أوقفت الدفعات حتى المراجعة')
 self:changed()
end
function Wallet:onReply(r)
 if not self:linked() or self:locked() or type(r)~='table' or not validId(r.id) then return end
 if r.id==self.probeId and r.delta==0 and r.status=='balance' then
  self.lastSeen=self:now();self.available=integer(r.before,0,9999999999);self.balance=self.available and r.before or nil
  self:changed();return
 end
 local p=self.ledger.pending
 if not p or r.id~=p.id or r.delta~=p.delta then return end
 local status=r.status
 if status=='conflict' or status=='ambiguous' then return self:lock(status) end
 if status=='pending' or status=='busy' then return end
 if status=='unavailable' then self.available=false;self:changed();return end
 if status=='insufficient' or status=='rejected' then
  -- A nonzero balance change or unreadable result on SDK refusal is ambiguous.
  if not integer(r.before,0,9999999999) or r.after~=r.before then return self:lock('unverified-rejection') end
  self.ledger.pending=nil
  if not save(self) then self.ledger.pending=p;return end
  self.balance=r.after;self.lastSeen=self:now();self.available=true
  self:notify('IBRA Wallet: لم تُنفّذ العملية / payment declined');self:changed();return
 end
 if status~='applied' then return end
 if not integer(r.before,0,9999999999) or not integer(r.after,0,9999999999) or r.after~=r.before+p.delta then
  return self:lock('invalid-result')
 end
 local s=self.state.venues[p.venue];if not s then return self:lock('unknown-venue') end
 if p.kind=='buy' and s.owned then return self:lock('already-owned') end
 if p.kind=='earn' and not s.owned then return self:lock('not-owned') end
 local old={spent=self.state.spent,earned=self.state.earned,visits=self.state.visits,
  venue=copy(s),linkedEarned=self.ledger.linkedEarned,linkedSpent=self.ledger.linkedSpent}
 if p.kind=='buy' then
  self.state.spent=self.state.spent-p.delta;self.ledger.linkedSpent=self.ledger.linkedSpent-p.delta
  s.owned=true;s.enabled=p.openAfter
 else
  self.state.earned=self.state.earned+p.delta;self.ledger.linkedEarned=self.ledger.linkedEarned+p.delta
  self.state.visits=self.state.visits+1;s.visits=s.visits+1;s.income=s.income+p.delta
 end
 -- Ownership/ledger and pending removal saved together. Ignore duplicate response after commit.
 self.ledger.pending=nil
 if not save(self) then
  self.state.spent=old.spent;self.state.earned=old.earned;self.state.visits=old.visits
  for k in pairs(s) do s[k]=nil end;for k,v in pairs(old.venue) do s[k]=v end
  self.ledger.linkedEarned=old.linkedEarned;self.ledger.linkedSpent=old.linkedSpent;self.ledger.pending=p
  return
 end
 self.balance=r.after;self.lastSeen=self:now();self.available=true
 self:notify(p.kind=='buy' and ('تم الشراء من فلوس اللعبة: $'..(-p.delta)) or ('إبرا: +$'..p.delta..' إلى فلوس اللعبة'))
 self:changed()
end
return M
