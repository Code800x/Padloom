#include "profile.hpp"
#include "profile_settings.hpp"
#include "macros.hpp"
#include "partial_write.hpp"
#include <algorithm>
#include <cstdio>

using namespace padloom;

#define CHECK(expr) do { if (!(expr)) { std::fprintf(stderr, "Linha %d: %s\n", __LINE__, #expr); return 1; } } while (0)

int main() {
    std::array<Byte, ProfileBytes{}.size() + 1> storage;
    auto sample = std::span{storage}.first<840>();
    for (unsigned i = 0; i < sample.size(); ++i) sample[i] = static_cast<Byte>(i * 37);
    sample[0] = 1;
    sample[1] = 3;
    sample[2] = 83;
    sample[770] = 0x2d;
    sample[771] = 0x4e;
    sample[772] = sample[773] = 0;
    auto first = sample.first<10>();
    Fragments parts;
    ProfileV31 profile;
    for (int i = 83; i > 0; --i)
        CHECK(parts.add(i, sample.subspan(i * 10).first<10>()));
    CHECK(parts.assemble(profile) == ProfileStatus::badLength);
    Fragments gap = parts;
    CHECK(gap.add(255, first));
    CHECK(gap.assemble(profile) == ProfileStatus::badLength);
    CHECK(parts.add(0, first));
    CHECK(parts.add(0, first));
    CHECK(!parts.add(0, sample.subspan<10, 10>()));
    CHECK(parts.assemble(profile) == ProfileStatus::ok);
    CHECK(profile.name[0] == 0x4e2d && profile.name[1] == 0);
    CHECK(std::ranges::equal(profile.encode(), sample));
    // Test every source/destination with a prior turbo binding, including
    // entries crossing parcel boundaries. Replay packets onto the original.
    for (int id = 0; validButton(id); ++id) {
        const auto button = static_cast<GamepadButton>(id);
        const auto offset = targetOffset(button);
        CHECK(offset == 13 + 3 * id);
        for (int dest = 0; dest <= identityTarget; ++dest) {
            if (!validDestination(dest)) continue;
            auto before = profile.encode();
            before[offset] = 0xfe;
            before[offset+1] = 1;
            before[offset+2] = 20;
            before[versionOffset] = before[versionOffset+1] = 255;
            auto after = newMapping(before, button, static_cast<Byte>(dest));
            auto expected = before;
            expected[offset] = dest;
            expected[offset+1] = expected[offset+2] = 0;
            expected[225] = expected[226] = 0;
            CHECK(after == expected);
            auto run = profilePackets(0, before, after);
            CHECK(run.count == (offset + 2) / 10 - offset / 10 + 1);
            CHECK((run.start == Packet{0xa5, 0x23, static_cast<Byte>(offset / 10),
                                        static_cast<Byte>(run.count), 0xa0, 0}));
            for (unsigned i = 0; i < run.count; ++i) {
                const auto &packet = run.data[i];
                CHECK(packet[0] == 0xa5 && packet[1] == 0x24 && packet[12] == 0xa0 && packet[13] == i);
                std::copy_n(packet.begin()+2, 10, before.begin()+(run.start[2]+i)*10);
            }
            before[225] = before[226] = 0; // Save command writes the version.
            CHECK(before == expected);
            CHECK(profilePackets(0, before, after).count == 0);
        }
    }
    profile.name[0] = 0x00e9;
    sample[770] = 0xe9;
    sample[771] = 0;
    CHECK(std::ranges::equal(profile.encode(), sample));
    CHECK(parts.add(255, first));
    CHECK(parts.assemble(profile) == ProfileStatus::badLength);
    CHECK(ProfileV31::decode(sample.first<839>(), profile) == ProfileStatus::badLength);
    CHECK(ProfileV31::decode(storage, profile) == ProfileStatus::badLength);
    ProfileBytes base{};
    base[0]=1; base[1]=3; base[2]=83;
    auto edit=base;
    const std::array curve{3,4,32,25,110,115,127};
    CHECK(updateSection(edit,0,curve));
    const auto baseline = edit;
    CHECK(updateSection(edit,0,std::array{3,4,32,25,110,115,127,1}));
    auto expected = baseline;
    expected[800] = 1;
    CHECK(edit == expected);
    const auto circular = edit;
    CHECK(!updateSection(edit,0,std::array{3,4,32,25,110,115,127,42}));
    CHECK(edit == circular);
    edit = baseline;
    CHECK(!updateSection(edit,0,std::array{3,127,32,25,110,115,127}));
    CHECK(std::equal(edit.begin()+109,edit.begin()+116,curve.begin()));
    auto withTriggerVibration = edit;
    CHECK(updateSection(withTriggerVibration,5,std::array{0,0,0,0,0,0,0,0,0,1,45,55}));
    auto expectedVibration = edit;
    expectedVibration[154]=1; expectedVibration[160]=45; expectedVibration[174]=55;
    CHECK(withTriggerVibration == expectedVibration);
    CHECK(!updateSection(withTriggerVibration,5,std::array{0,0,0,0,0,0,0,0,0,1,101,55}));
    CHECK(withTriggerVibration == expectedVibration);
    CHECK(setMacro(edit,GamepadButton::m3,{{0,0,4,1},{10,0,4,0}},1));
    CHECK(setMacro(edit,GamepadButton::m4,{{0,0,7,1},{12,0,7,0}},2));
    auto decoded=readMacros(edit);
    CHECK(decoded && decoded->size()==2 && (*decoded)[1].events[1][0]==12);
    CHECK(setMacro(edit,GamepadButton::m3,{},1));
    CHECK(readMacros(edit)->size()==1 && edit[targetOffset(GamepadButton::m4)]==32);
    edit[nameOffset]='Z'; edit[225]=17;
    for (Byte slot=0;slot<4;++slot) {
        auto run=profilePackets(slot,base,edit);
        CHECK(run.start[5]==slot && run.count>2);
        auto replay=base;
        for (unsigned i=0;i<run.count;++i) {
            CHECK(run.data[i][13]==i);
            std::copy_n(run.data[i].begin()+2,10,replay.begin()+10*(run.start[2]+i));
        }
        replay[225]=17;
        CHECK(replay==edit);
    }
    sample[1] = 4;
    CHECK(ProfileV31::decode(sample, profile) == ProfileStatus::unknownFormat);
}
