#pragma once
#include <algorithm>
#include <array>
#include <climits>
#include <cstdint>
#include <linux/input.h>
#include <optional>

// Decode transitions even when press and release arrive in the same evdev read.
struct InputHistory {
    static constexpr std::array keys{BTN_DPAD_UP,BTN_DPAD_RIGHT,BTN_DPAD_DOWN,BTN_DPAD_LEFT,BTN_SOUTH,BTN_EAST,BTN_SELECT,BTN_NORTH,BTN_WEST,BTN_START,BTN_TL,BTN_TR,0,0,BTN_THUMBL,BTN_THUMBR};
    int last=-1, duration=-1;

    std::optional<int> consume(const input_event &event,const std::array<std::optional<int>,2> &triggerMidpoints) {
        if(event.type==EV_SYN && event.code==SYN_DROPPED) { *this={}; synchronizing=true; }
        if(synchronizing) {
            if(event.type==EV_SYN && event.code==SYN_REPORT) synchronizing=false;
            return {};
        }
        auto time=int64_t(event.input_event_sec)*1000000+event.input_event_usec;
        if(event.type==EV_KEY && event.value!=2 && event.code) {
            auto key=std::find(keys.begin(),keys.end(),event.code);
            if(key!=keys.end()) return record(int(key-keys.begin()),event.value!=0,time);
        } else if(event.type==EV_ABS && (event.code==ABS_HAT0X || event.code==ABS_HAT0Y)) {
            int axis=event.code==ABS_HAT0Y;
            auto direction=[axis](int v){ return axis ? (v>0?2:0) : (v>0?1:3); };
            if(hats[axis]!=event.value) {
                if(hats[axis]) record(direction(hats[axis]),false,time);
                hats[axis]=event.value;
                if(event.value) return record(direction(event.value),true,time);
            }
        } else if(event.type==EV_ABS && (event.code==ABS_Z || event.code==ABS_RZ)) {
            int axis=event.code==ABS_RZ;
            if(triggerMidpoints[axis]) return record(12+axis,event.value>*triggerMidpoints[axis],time);
        }
        return {};
    }
private:
    std::array<std::optional<int64_t>,16> starts{};
    std::array<int,2> hats{};
    bool synchronizing=false;

    std::optional<int> record(int key,bool pressed,int64_t time) {
        auto &start=starts[key];
        if(pressed && !start) { start=time; last=key; duration=-1; return key; }
        if(!pressed && start) {
            duration=int(std::clamp<int64_t>((time-*start)/1000,0,INT_MAX));
            start.reset(); last=key;
        }
        return {};
    }
};
