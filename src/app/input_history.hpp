#pragma once
#include <algorithm>
#include <array>
#include <climits>
#include <cstdint>
#include <linux/input.h>
#include <optional>
#include <functional>

// evdev emits frames when input changes. This measures the observed event stream.
struct InputReportRate {
    int64_t first = 0;
    int count = 0;

    std::optional<int> consume(const input_event &event) {
        if (event.type != EV_SYN) return {};
        if (event.code == SYN_DROPPED) {
            *this = {};
            return 0;
        }
        if (event.code != SYN_REPORT) return {};
        const auto now = int64_t(event.input_event_sec) * 1000000 + event.input_event_usec;
        const auto elapsed = now - first;
        if (!count || elapsed < 0 || elapsed > 2000000) {
            first = now;
            count = 1;
            return {};
        }
        ++count;
        if (elapsed < 500000) return {};
        const int rate = int((int64_t(count - 1) * 1000000 + elapsed / 2) / elapsed);
        first = now;
        count = 1;
        return rate;
    }
};

// Decode transitions even when press and release arrive in the same evdev read.
struct InputHistory {
    static constexpr std::array keys{BTN_DPAD_UP,BTN_DPAD_RIGHT,BTN_DPAD_DOWN,BTN_DPAD_LEFT,BTN_SOUTH,BTN_EAST,BTN_SELECT,BTN_NORTH,BTN_WEST,BTN_START,BTN_TL,BTN_TR,0,0,BTN_THUMBL,BTN_THUMBR};
    int last=-1, duration=-1;

    using Observer = std::function<void(int, bool, int64_t)>;
    std::optional<int> consume(const input_event &event,const std::array<std::optional<int>,2> &triggerMidpoints,
                               const Observer &observer = {}) {
        if(event.type==EV_SYN && event.code==SYN_DROPPED) { *this={}; synchronizing=true; }
        if(synchronizing) {
            if(event.type==EV_SYN && event.code==SYN_REPORT) synchronizing=false;
            return {};
        }
        auto time=int64_t(event.input_event_sec)*1000000+event.input_event_usec;
        if(event.type==EV_KEY && event.value!=2 && event.code) {
            auto key=std::find(keys.begin(),keys.end(),event.code);
            if(key!=keys.end()) return record(int(key-keys.begin()),event.value!=0,time,observer);
        } else if(event.type==EV_ABS && (event.code==ABS_HAT0X || event.code==ABS_HAT0Y)) {
            int axis=event.code==ABS_HAT0Y;
            auto direction=[axis](int v){ return axis ? (v>0?2:0) : (v>0?1:3); };
            if(hats[axis]!=event.value) {
                if(hats[axis]) record(direction(hats[axis]),false,time,observer);
                hats[axis]=event.value;
                if(event.value) return record(direction(event.value),true,time,observer);
            }
        } else if(event.type==EV_ABS && (event.code==ABS_Z || event.code==ABS_RZ)) {
            int axis=event.code==ABS_RZ;
            if(triggerMidpoints[axis]) return record(12+axis,event.value>*triggerMidpoints[axis],time,observer);
        }
        return {};
    }
private:
    std::array<std::optional<int64_t>,16> starts{};
    std::array<int,2> hats{};
    bool synchronizing=false;

    std::optional<int> record(int key,bool pressed,int64_t time,const Observer &observer) {
        auto &start=starts[key];
        if(pressed && !start) {
            start=time; last=key; duration=-1;
            if (observer) observer(key,true,time);
            return key;
        }
        if(!pressed && start) {
            duration=int(std::clamp<int64_t>((time-*start)/1000,0,INT_MAX));
            start.reset(); last=key;
            if (observer) observer(key,false,time);
        }
        return {};
    }
};
