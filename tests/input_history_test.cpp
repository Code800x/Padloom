#include "input_history.hpp"
int main() {
    InputHistory history;
    std::array<std::optional<int>,2> thresholds{127,127};
    int downs=0, ups=0, releasedDirection=-1;
    InputHistory::Observer observe=[&](int key,bool down,int64_t) {
        if (down) ++downs;
        else { ++ups; if (key<4) releasedDirection=key; }
    };
    auto event=[&](int us,int type,int code,int value) {
        input_event e{}; e.input_event_sec=1; e.input_event_usec=us; e.type=type; e.code=code; e.value=value;
        return history.consume(e,thresholds,observe);
    };
    if(event(0,EV_KEY,BTN_SOUTH,1)!=4 || event(5000,EV_KEY,BTN_SOUTH,0) || history.duration!=5) return 1;
    if(event(6000,EV_ABS,ABS_HAT0Y,-1)!=0 || event(7000,EV_ABS,ABS_HAT0Y,1)!=2) return 2;
    if(event(8000,EV_ABS,ABS_Z,200)!=12 || event(10000,EV_ABS,ABS_Z,20) || history.duration!=2) return 3;
    event(11000,EV_SYN,SYN_DROPPED,0);
    if(event(12000,EV_KEY,BTN_SOUTH,1) || history.last!=-1) return 4;
    event(13000,EV_SYN,SYN_REPORT,0);
    if(event(14000,EV_KEY,BTN_SOUTH,1)!=4) return 5;
    if (downs!=5 || ups!=3 || releasedDirection!=0) return 6;
    InputReportRate reports;
    input_event frame{};
    frame.type=EV_SYN;
    frame.code=SYN_REPORT;
    frame.input_event_sec=1;
    for (int i=0; i<500; ++i) {
        frame.input_event_usec=1000*i;
        if (reports.consume(frame)) return 7;
    }
    frame.input_event_usec=500000;
    if (reports.consume(frame)!=1000) return 8;
    frame.code=SYN_DROPPED;
    if (reports.consume(frame)!=0) return 9;
    return 0;
}
