#pragma once
#include "profile.hpp"
#include <algorithm>
#include <vector>

namespace padloom {
// Version 3.1 uses a six-byte directory and four-byte event records.
struct Macro {
    Byte button;
    Byte mode;
    std::vector<std::array<Byte,4>> events;
};
inline std::optional<std::vector<Macro>> readMacros(const ProfileBytes &bytes) {
    constexpr int base = 236, end = 768;
    if (bytes[230] > 5) return {};
    std::vector<Macro> macros;
    int previousEnd = base;
    for (int i=0; i<bytes[230]; ++i) {
        int pos = base + 4*bytes[231+i];
        if (pos < previousEnd || pos+4 > end) return {};
        int count = bytes[pos+1] | bytes[pos+2]<<8;
        if (count > 64 || pos+4+4*count > end) return {};
        Macro macro{bytes[pos],bytes[pos+3],{}};
        for (int j=0; j<count; ++j) {
            std::array<Byte,4> event;
            std::copy_n(bytes.begin()+pos+4+j*4,4,event.begin());
            macro.events.push_back(event);
        }
        previousEnd = pos+4+4*count;
        macros.push_back(std::move(macro));
    }
    return macros;
}
inline bool setMacro(ProfileBytes &bytes, GamepadButton button, std::vector<std::array<Byte,4>> events, Byte mode) {
    if (!validButton(static_cast<int>(button)) || events.size()>64 || mode<1 || mode>3) return false;
    auto list = readMacros(bytes);
    if (!list) return false;
    const auto id = static_cast<Byte>(button);
    auto found = std::find_if(list->begin(),list->end(),[id](const Macro &m){return m.button==id;});
    if (events.empty()) {
        if (found == list->end()) return false;
        list->erase(found);
    } else {
        Macro updated{id,mode,std::move(events)};
        if (found != list->end()) *found=std::move(updated);
        else list->push_back(std::move(updated));
    }
    if (list->size()>5) return false;
    std::size_t size=6;
    for (const auto &m:*list) size+=4+4*m.events.size();
    if (size>538) return false;
    // Keep inactive bytes and unrelated version-specific extensions intact.
    std::fill_n(bytes.begin()+230,6,0);
    bytes[230]=list->size();
    unsigned pos=236;
    for (unsigned i=0;i<list->size();++i) {
        const auto &m=(*list)[i];
        bytes[231+i]=(pos-236)/4;
        bytes[pos++]=m.button; bytes[pos++]=m.events.size(); bytes[pos++]=0; bytes[pos++]=m.mode;
        for (const auto &event:m.events) {std::copy(event.begin(),event.end(),bytes.begin()+pos); pos+=4;}
    }
    auto offset=targetOffset(button);
    if (std::any_of(list->begin(),list->end(),[id](const Macro &m){return m.button==id;})) {
        bytes[offset]=32; bytes[offset+1]=bytes[offset+2]=0;
    } else if (bytes[offset]==32) bytes[offset]=identityTarget;
    return true;
}
}
