#pragma once
#include <charconv>
#include <cstdint>
#include <map>
#include <optional>
#include <string>
#include <string_view>

namespace ibra {
constexpr std::int64_t max_credit=10000, max_debit=1000000;
constexpr char request_event[]="ibra-nightlife:wallet-request";
constexpr char reply_event[]="ibra-nightlife:wallet-result";

struct Request { std::string id; std::int64_t delta=0; };
inline bool valid_id(std::string_view id) {
    if (id.empty() || id.size()>64) return false;
    for (char c : id) if (!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='-'||c=='_')) return false;
    return true;
}
inline std::optional<Request> parse(std::string_view json) {
    // Strict JSON string, intentionally not a permissive JSON object. Lua sends "v1|id|delta".
    if (json.size() > 100 || json.size() < 8 || json.front()!='"'||json.back()!='"') return {};
    json.remove_prefix(1); json.remove_suffix(1);
    if(json.substr(0,3)!="v1|") return {};
    json.remove_prefix(3);
    auto i=json.find('|'); if(i==json.npos || !valid_id(json.substr(0,i))) return {};
    Request r{std::string(json.substr(0,i)),0};
    auto a=json.substr(i+1); if(a.empty()||a.size()>8) return {};
    auto [p, ec]=std::from_chars(a.data(),a.data()+a.size(),r.delta);
    if(ec!=std::errc{}||p!=a.data()+a.size()||r.delta>max_credit||r.delta< -max_debit) return {};
    if(std::to_string(r.delta)!=a) return {}; // rejects leading zeros and -0
    return r;
}

enum class Phase { attempt, applied, rejected, ambiguous };
inline const char* phase_name(Phase p) {
    switch(p){case Phase::attempt:return "attempt"; case Phase::applied:return "applied"; case Phase::rejected:return "rejected"; default:return "ambiguous";}
}
inline std::optional<Phase> parse_phase(std::string_view p) {
    for(auto phase:{Phase::attempt,Phase::applied,Phase::rejected,Phase::ambiguous}) if(p==phase_name(phase))return phase;
    return {};
}
struct Record { Request req; Phase phase; std::int64_t before,after; };
struct Reply { std::string id,status; std::int64_t delta,before,after; };
inline std::string json_reply(const Reply& r) {
    // id and status consist of validated ASCII; no escaping needed.
    return "{\"id\":\""+r.id+"\",\"status\":\""+r.status+"\",\"delta\":"+std::to_string(r.delta)+",\"before\":"+std::to_string(r.before)+",\"after\":"+std::to_string(r.after)+"}";
}
struct Wallet { virtual ~Wallet()=default; virtual std::int64_t get()=0; virtual bool add(std::int64_t)=0; };
struct Journal { virtual ~Journal()=default; virtual bool append(const Record&)=0; virtual bool ok()const=0; };

class Bridge {
    Wallet& wallet_;
    Journal& journal_;
    std::map<std::string,Record> records_;
    std::optional<Record> pending_;
    std::uint64_t started_=0;
    bool faulted_=false;
    Reply reply(const Request& r,std::string status,std::int64_t before=-1,std::int64_t after=-1) const {
        return {r.id,std::move(status),r.delta,before,after};
    }
    Reply settle(Phase p,std::int64_t after) {
        Record r=*pending_; pending_.reset(); r.phase=p; r.after=after;
        if(!journal_.append(r)) {
            faulted_=true; // durable 'attempt' remains. Never apply or retry again.
            return reply(r.req,"ambiguous",r.before,after);
        }
        records_[r.req.id]=r;
        return reply(r.req,phase_name(p),r.before,after);
    }
public:
    Bridge(Wallet& w,Journal& j, std::map<std::string,Record> prior={}):wallet_(w),journal_(j),records_(std::move(prior)){}
    Reply request(const Request& r,std::uint64_t now) {
        if(!valid_id(r.id)||r.delta>max_credit||r.delta< -max_debit) return {"","invalid",0,-1,-1};
        if(r.delta==0) return reply(r,"balance",wallet_.get());
        auto found=records_.find(r.id);
        if(found!=records_.end()) {
            auto& k=found->second;
            if(k.req.delta!=r.delta) return reply(r,"conflict");
            const bool in_flight=pending_&&pending_->req.id==r.id;
            return reply(r,k.phase==Phase::attempt?(in_flight?"pending":"ambiguous"):phase_name(k.phase),k.before,k.after);
        }
        if(faulted_||!journal_.ok()) return reply(r,"unavailable");
        if(pending_) return reply(r,"busy");
        auto before=wallet_.get();
        if(before<0) return reply(r,"unavailable");
        if(r.delta<0 && before< -r.delta) return reply(r,"insufficient",before,before);
        if(before>9999999999ll) return reply(r,"unavailable",before,before);
        Record attempt{r,Phase::attempt,before,-1};
        if(!journal_.append(attempt)) { faulted_=true; return reply(r,"unavailable",before,before); }
        records_.emplace(r.id,attempt); pending_=attempt; started_=now;
        // The durable record precedes the only mutation. Repeated IDs can't call add again.
        if(!wallet_.add(r.delta)) return settle(Phase::rejected,wallet_.get());
        return reply(r,"pending",before);
    }
    std::optional<Reply> poll(std::uint64_t now) {
        if(!pending_) return {};
        auto r=*pending_; auto after=wallet_.get();
        if(after==r.before+r.req.delta) return settle(Phase::applied,after);
        // No retry and no automatic refund on partial/concurrent changes, caps or timeout.
        if(now-started_>=5000) return settle(Phase::ambiguous,after);
        return {};
    }
};

// Replay durable rows; malformed, conflicting or incomplete rows cause the plugin to refuse mutations.
inline bool absorb(std::map<std::string,Record>& records,const Record& r) {
    if(!valid_id(r.req.id)||r.req.delta==0||r.req.delta>max_credit||r.req.delta< -max_debit||r.before<0||r.before>9999999999ll) return false;
    if(r.phase==Phase::attempt && r.after!=-1) return false;
    if(r.phase==Phase::applied && r.after!=r.before+r.req.delta) return false;
    auto old=records.find(r.req.id);
    if(old==records.end()) {
        if(r.phase!=Phase::attempt) return false;
        records.emplace(r.req.id,r); return true;
    }
    if(old->second.phase!=Phase::attempt||r.phase==Phase::attempt||old->second.req.delta!=r.req.delta||old->second.before!=r.before) return false;
    old->second=r; return true;
}
}
