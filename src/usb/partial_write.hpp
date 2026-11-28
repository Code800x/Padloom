#pragma once
#include "profile.hpp"
#include <algorithm>

namespace padloom {
using Packet = std::array<Byte, 15>;
struct MappingRun {
    Packet start{};
    std::array<Packet, 84> data{};
    unsigned count = 0;
};

// A partial run is contiguous. An unchanged fragment between edits must be
// transmitted at its true relative position. The save command owns the token.
inline MappingRun profilePackets(Byte slot, const ProfileBytes &before, ProfileBytes after) {
    after[versionOffset] = before[versionOffset];
    after[versionOffset+1] = before[versionOffset+1];
    MappingRun run;
    const auto first = std::mismatch(before.begin(), before.end(), after.begin()).first;
    if (first == before.end()) return run;
    const auto last = std::mismatch(before.rbegin(), before.rend(), after.rbegin()).first.base()-1;
    constexpr auto size = Fragment{}.size();
    const unsigned start = (first-before.begin())/size;
    const unsigned end = (last-before.begin())/size;
    run.count = end-start+1;
    run.start = {0xa5, 0x23, static_cast<Byte>(start), static_cast<Byte>(run.count), 0xa0, slot};
    for (unsigned i=0; i<run.count; ++i) {
        auto &packet = run.data[i];
        packet = {0xa5, 0x24};
        std::copy_n(after.begin()+(start+i)*size, size, packet.begin()+2);
        packet[12] = 0xa0;
        packet[13] = static_cast<Byte>(i);
    }
    return run;
}
}
