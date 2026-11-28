#pragma once

#include <array>
#include <cstdint>
#include <optional>
#include <span>

namespace padloom {
using Byte = std::uint8_t;
using Fragment = std::array<Byte, 10>;
using ProfileBytes = std::array<Byte, 840>;
inline constexpr std::size_t nameOffset = 770;
// XInput key table: 32 three-byte entries starting at offset 13.
enum class GamepadButton : Byte {
    up, right, down, left, a, b, select, x, y, start, lb, rb, lt, rt,
    leftStick, rightStick, c, z, m1, m2, m3, m4
};
constexpr bool validButton(int id) {
    return id >= 0 && id <= static_cast<int>(GamepadButton::m4);
}
inline constexpr Byte identityTarget = 0xff;
constexpr bool validDestination(int id) {
    return validButton(id) || id == identityTarget;
}
constexpr std::size_t targetOffset(GamepadButton button) {
    return 13 + static_cast<Byte>(button) * 3;
}
inline constexpr Byte buttonA = static_cast<Byte>(GamepadButton::a);
inline constexpr std::size_t versionOffset = 225;

constexpr ProfileBytes newMapping(ProfileBytes bytes, GamepadButton button, Byte destination) {
    const auto offset = targetOffset(button);
    bytes[offset] = destination;
    bytes[offset + 1] = bytes[offset + 2] = 0;
    const auto next = static_cast<std::uint16_t>((bytes[versionOffset] << 8 | bytes[versionOffset+1]) + 1);
    bytes[versionOffset] = static_cast<Byte>(next >> 8);
    bytes[versionOffset+1] = static_cast<Byte>(next);
    return bytes;
}
using Name = std::array<char16_t, 10>;

enum class ProfileStatus { ok, badLength, unknownFormat };

struct ProfileV31 {
    std::array<Byte, nameOffset> prefix;
    Name name;
    std::array<Byte, ProfileBytes{}.size() - nameOffset - 2 * Name{}.size()> suffix;

    static ProfileStatus decode(std::span<const Byte> bytes, ProfileV31 &profile);
    ProfileBytes encode() const;
};

class Fragments {
public:
    bool add(Byte index, std::span<const Byte, Fragment{}.size()> data);
    ProfileStatus assemble(ProfileV31 &profile) const;
    const auto &entries() const { return parts; }
    unsigned count() const { return received; }
private:
    std::array<std::optional<Fragment>, 256> parts{};
    unsigned received = 0;
};
}
