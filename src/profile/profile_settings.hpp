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
inline constexpr std::array<int,2> stickCircularityOffsets{800, 812};
// V3.1 trigger vibration switch and linear-mode intensity for LT and RT.
inline constexpr std::array<int,3> triggerVibrationOffsets{154,160,174};
inline bool updateSection(ProfileBytes &bytes, int section, std::span<const int> values) {
    if (section<0 || section>=static_cast<int>(sections.size())) return false;
    const auto &s=sections[section];
    const bool withCircularity = section < 2 && values.size() == static_cast<unsigned>(s.count + 1);
    const bool withTriggerVibration = section == int(Section::vibration)
        && values.size() == static_cast<unsigned>(s.count + triggerVibrationOffsets.size());
    if (!withCircularity && !withTriggerVibration && values.size() != static_cast<unsigned>(s.count)) return false;
    if (withTriggerVibration) {
        for (size_t i=0; i<triggerVibrationOffsets.size(); ++i) {
            const int value=values[s.count+i];
            if (value != bytes[triggerVibrationOffsets[i]] && (value < 0 || value > (i==0 ? 1 : 100))) return false;
        }
    }
    if (withCircularity) {
        const int value = values[s.count];
        if (value != bytes[stickCircularityOffsets[section]] && (value < 0 || value > 1)) return false;
    }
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
    std::copy_n(values.begin(), s.count, bytes.begin()+s.offset);
    if (withCircularity) bytes[stickCircularityOffsets[section]] = values[s.count];
    if (withTriggerVibration)
        for (size_t i=0; i<triggerVibrationOffsets.size(); ++i)
            bytes[triggerVibrationOffsets[i]]=values[s.count+i];
    return true;
}
}
