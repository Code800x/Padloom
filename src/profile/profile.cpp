#include "profile.hpp"
#include <algorithm>

namespace padloom {
bool Fragments::add(Byte index, std::span<const Byte, Fragment{}.size()> data) {
    auto &part = parts[index];
    if (part) return std::ranges::equal(*part, data);
    std::ranges::copy(data, part.emplace().begin());
    ++received;
    return true;
}

ProfileStatus Fragments::assemble(ProfileV31 &profile) const {
    ProfileBytes bytes;
    constexpr auto required = bytes.size() / Fragment{}.size();
    if (received != required) return ProfileStatus::badLength;
    auto output = bytes.begin();
    for (std::size_t i = 0; i < required; ++i) {
        if (!parts[i]) return ProfileStatus::badLength;
        output = std::ranges::copy(*parts[i], output).out;
    }
    return ProfileV31::decode(bytes, profile);
}

ProfileStatus ProfileV31::decode(std::span<const Byte> bytes, ProfileV31 &profile) {
    if (bytes.size() != ProfileBytes{}.size()) return ProfileStatus::badLength;
    if (bytes[0] != 1 || bytes[1] != 3 || (bytes[2] != 83 && bytes[2] != 84)) return ProfileStatus::unknownFormat;
    std::ranges::copy(bytes.first(nameOffset), profile.prefix.begin());
    auto pos = nameOffset;
    for (auto &unit : profile.name) {
        unit = bytes[pos] | (bytes[pos + 1] << 8);
        pos += 2;
    }
    std::ranges::copy(bytes.subspan(pos), profile.suffix.begin());
    return ProfileStatus::ok;
}

ProfileBytes ProfileV31::encode() const {
    ProfileBytes bytes;
    auto out = std::ranges::copy(prefix, bytes.begin()).out;
    for (auto unit : name) {
        *out++ = static_cast<Byte>(unit);
        *out++ = static_cast<Byte>(unit >> 8);
    }
    std::ranges::copy(suffix, out);
    return bytes;
}
}
