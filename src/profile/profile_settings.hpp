#pragma once
#include "profile.hpp"
#include <algorithm>

namespace padloom {
enum class Section { leftStick, rightStick, leftTrigger, rightTrigger, motion, vibration };
struct SectionInfo { int offset, count; std::array<int,9> maximum; };
inline constexpr std::array<SectionInfo,6> sections{{
    {109,7,{3,127,127,127,127,127,127}}, {116,7,{3,127,127,127,127,127,127}},
    {123,7,{0,255,255,255,255,255,255}}, {130,7,{0,255,255,255,255,255,255}},
    {137,8,{3,255,2,127,100,100,1,255}}, {145,9,{255,255,255,255,100,255,255,255,100}}
}};
inline bool updateSection(ProfileBytes &bytes, int section, std::span<const int> values) {
    if (section<0 || section>=static_cast<int>(sections.size())) return false;
    const auto &s=sections[section];
    if (values.size()!=static_cast<unsigned>(s.count)) return false;
    for (int i=0;i<s.count;++i) {
        // Preserve unrecognised existing values when editing another field.
        if (values[i]!=bytes[s.offset+i] && (values[i]<0 || values[i]>s.maximum[i])) return false;
    }
    if (section<=3) {
        if (values[1]>=values[6] || values[2]>values[4] || values[3]>values[5]) return false;
        if ((section==2 || section==3) && values[0]!=bytes[s.offset]) return false;
    }
    if (section==5) {
        for (int i:{0,1,5}) if (values[i]!=0 && values[i]!=255 && values[i]!=bytes[s.offset+i]) return false;
        if (values[2]>values[3] || values[6]>values[7]) return false;
    }
    std::copy(values.begin(), values.end(), bytes.begin()+s.offset);
    return true;
}
}
