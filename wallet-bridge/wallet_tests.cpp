#include "wallet_core.hpp"
#ifdef NDEBUG
#undef NDEBUG
#endif
#include <cassert>
#include <iostream>
#include <vector>
using namespace ibra;
struct FakeWallet : Wallet {
    std::int64_t balance=1000, target=1000; int calls=0; bool accept=true, delay=true;
    std::int64_t get() override { return balance; }
    bool add(std::int64_t d) override { ++calls; if(!accept)return false;target=balance+d;if(!delay)balance=target;return true; }
};
struct FakeJournal : Journal {
    bool good=true; std::vector<Record> rows;
    bool append(const Record&r)override{if(!good)return false;rows.push_back(r);return true;}
    bool ok()const override{return good;}
};
int main(){
    assert(parse("\"v1|abc-1|75\"")->delta==75);
    assert(parse("\"v1|abc-2|-1000000\"")->delta==-1000000);
    assert(!parse("\"v1|bad id|75\""));assert(!parse("\"v1|x|10001\""));assert(!parse("\"v1|x|-1000001\""));
    assert(!parse("\"v1|x|1e2\""));assert(!parse("\"v1|x|007\""));assert(!parse("\"v1|x|-0\""));assert(!parse("{\"delta\":1}"));
    FakeWallet w;FakeJournal j;Bridge b(w,j);
    assert(b.request({"read",0},0).status=="balance"); assert(w.calls==0);
    assert(b.request({"tooexpensive",-1001},0).status=="insufficient");assert(w.calls==0);
    assert(b.request({"ticket1",75},1).status=="pending");assert(w.calls==1&&j.rows.size()==1);
    assert(b.request({"ticket1",75},2).status=="pending");assert(w.calls==1);
    assert(b.request({"ticket1",76},2).status=="conflict");assert(w.calls==1);
    assert(b.request({"ticket2",75},2).status=="busy");
    assert(!b.poll(100));w.balance=w.target;auto paid=b.poll(500);assert(paid&&paid->status=="applied"&&paid->after==1075);
    assert(b.request({"ticket1",75},501).status=="applied"&&w.calls==1);
    assert(b.request({"buy",-100},600).status=="pending");w.balance=w.target;assert(b.poll(601)->status=="applied");assert(w.balance==975);
    std::map<std::string,Record> saved;for(auto&r:j.rows)assert(absorb(saved,r));Bridge restarted(w,j,saved);
    assert(restarted.request({"buy",-100},0).status=="applied"&&w.calls==2);
    assert(restarted.request({"crash",35},0).status=="pending");
    saved.clear();for(auto&r:j.rows)assert(absorb(saved,r));Bridge aftercrash(w,j,saved);
    assert(aftercrash.request({"crash",35},0).status=="ambiguous"&&w.calls==3);
    FakeWallet w2;FakeJournal j2;Bridge b2(w2,j2);
    assert(b2.request({"timeout",40},100).status=="pending");assert(b2.poll(5100)->status=="ambiguous");assert(b2.request({"timeout",40},5200).status=="ambiguous"&&w2.calls==1);
    j2.good=false;assert(b2.request({"new",55},6000).status=="unavailable"&&w2.calls==1);
    FakeJournal j3;FakeWallet w3;Bridge b3(w3,j3); w3.accept=false;
    assert(b3.request({"refuse",10},0).status=="rejected"); assert(b3.request({"refuse",10},1).status=="rejected"&&w3.calls==1);
    w3.accept=true;assert(b3.request({"writefail",10},2).status=="pending");w3.balance=w3.target;j3.good=false;
    assert(b3.poll(3)->status=="ambiguous");assert(b3.request({"newer",5},4).status=="unavailable");
    std::cout<<"wallet bridge mocked tests PASS\n";
}
