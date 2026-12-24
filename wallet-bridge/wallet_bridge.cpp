#include "main.h" // Official ViceHook 0.31.0 SDK, no game offsets.
#include "wallet_core.hpp"
#include <filesystem>
#include <memory>
#include <sstream>

namespace {
HMODULE module;
decltype(&moneyGet) get_wallet=nullptr;
decltype(&moneyAdd) add_wallet=nullptr;
decltype(&eventEmit) emit_event=nullptr;
decltype(&eventSubscribe) subscribe_event=nullptr;

struct GameWallet : ibra::Wallet {
    std::int64_t get() override { return get_wallet(0); }
    bool add(std::int64_t amount) override { return add_wallet(0, amount)!=FALSE; }
};

class FileJournal : public ibra::Journal {
    HANDLE file_=INVALID_HANDLE_VALUE;
    bool ok_=false;
public:
    std::map<std::string,ibra::Record> rows;
    explicit FileJournal(const std::filesystem::path& path) {
        // Single writer; refuse concurrent plugin/process use. File is held until DLL unload.
        file_=CreateFileW(path.c_str(),GENERIC_READ|GENERIC_WRITE,FILE_SHARE_READ,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
        if(file_==INVALID_HANDLE_VALUE) return;
        LARGE_INTEGER size{};
        if(!GetFileSizeEx(file_,&size)||size.QuadPart<0||size.QuadPart>16*1024*1024) return;
        std::string data(static_cast<std::size_t>(size.QuadPart),'\0');
        DWORD got=0;
        if(!data.empty()&&(!ReadFile(file_,data.data(),static_cast<DWORD>(data.size()),&got,nullptr)||got!=data.size())) return;
        if(!data.empty()&&data.back()!='\n') return; // incomplete append: fail closed
        std::istringstream lines(data); std::string line;
        while(std::getline(lines,line)) {
            std::istringstream fields(line); ibra::Record r; std::string phase,extra;
            if(!(fields>>r.req.id>>r.req.delta>>phase>>r.before>>r.after)||(fields>>extra)) return;
            auto ph=ibra::parse_phase(phase); if(!ph) return;
            r.phase=*ph; if(!ibra::absorb(rows,r)) return;
        }
        LARGE_INTEGER end{};
        if(!SetFilePointerEx(file_,end,nullptr,FILE_END))return;
        ok_=true;
    }
    ~FileJournal() override { if(file_!=INVALID_HANDLE_VALUE)CloseHandle(file_); }
    bool ok() const override { return ok_; }
    bool append(const ibra::Record& r) override {
        if(!ok_)return false;
        auto row=r.req.id+" "+std::to_string(r.req.delta)+" "+ibra::phase_name(r.phase)+" "+std::to_string(r.before)+" "+std::to_string(r.after)+"\n";
        DWORD written=0;
        if(!WriteFile(file_,row.data(),static_cast<DWORD>(row.size()),&written,nullptr)||written!=row.size()||!FlushFileBuffers(file_)) {
            ok_=false;return false;
        }
        return true;
    }
};
std::unique_ptr<FileJournal> journal;
std::unique_ptr<GameWallet> wallet;
std::unique_ptr<ibra::Bridge> bridge;
void send(const ibra::Reply& r) {
    auto json=ibra::json_reply(r);
    emit_event(ibra::reply_event,json.c_str());
}
void on_request(const char*,const char* json,void*) {
    if(!json||!bridge)return;
    std::size_t len=0; while (len<101 && json[len]) ++len;
    if(len>100)return;
    auto req=ibra::parse(std::string_view(json,len));
    if(req)send(bridge->request(*req,GetTickCount64()));
}
template<typename T> T load(HMODULE host,const char* name) { return reinterpret_cast<T>(GetProcAddress(host,name)); }
void main_script() {
    auto host=GetModuleHandleW(L"ViceHook.dll");
    if(!host) return;
    get_wallet=load<decltype(get_wallet)>(host,"moneyGet");
    add_wallet=load<decltype(add_wallet)>(host,"moneyAdd");
    emit_event=load<decltype(emit_event)>(host,"eventEmit");
    subscribe_event=load<decltype(subscribe_event)>(host,"eventSubscribe");
    if(!get_wallet||!add_wallet||!emit_event||!subscribe_event)return;
    wchar_t path[32768]{};
    auto len=GetModuleFileNameW(module,path,32768);
    if(!len||len>=32768)return;
    auto folder=std::filesystem::path(path).parent_path();
    journal=std::make_unique<FileJournal>(folder/L"IBRA-Nightlife-wallet.journal");
    wallet=std::make_unique<GameWallet>();
    bridge=std::make_unique<ibra::Bridge>(*wallet,*journal,journal->rows);
    if(subscribe_event(module,ibra::request_event,on_request,nullptr)<=0)return;
    for(;;){ if(auto result=bridge->poll(GetTickCount64()))send(*result); WAIT(0); }
}
}
BOOL APIENTRY DllMain(HMODULE mod,DWORD reason,LPVOID) {
    if(reason==DLL_PROCESS_ATTACH){ module=mod;scriptRegister(mod,main_script); }
    else if(reason==DLL_PROCESS_DETACH){ scriptUnregister(mod); }
    return TRUE;
}
