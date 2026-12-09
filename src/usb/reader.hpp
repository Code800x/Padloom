#pragma once
#include "profile.hpp"
#include <functional>

namespace padloom {
enum class Query { identify, fragments, profile };

struct Reading {
    std::array<Byte, 4> header{}; // Model, packed firmware (two bytes), one-based slot.
    Fragments fragments;
    ProfileV31 profile{};
};

inline constexpr std::array<Byte, 4> editableDevice{85, 0x69, 0x30, 1};
inline bool supportedProfile(const Reading &r) {
    return r.header[0] == editableDevice[0] && r.header[1] == editableDevice[1]
        && (r.header[2] == 0x30 || r.header[2] == 0x33)
        && r.header[3] >= 1 && r.header[3] <= 4;
}
int applyProfile(const Reading &original, ProfileBytes edited, Reading &verified, bool restoreVersion = false);
using Lights = std::array<Byte,500>;
int readLights(const Reading &profile, Lights &lights);
int saveLights(const Reading &profile, const Lights &original, const Lights &edited, Reading &verified);
int previewSlot(const Reading &active, int slot, Reading &preview);
using ProfileList = std::array<std::optional<ProfileV31>,4>;
int listSlots(const Reading &original, ProfileList &profiles, const std::function<void(int)> &progress = {});
using HardwareSettings = std::array<Byte,11>;
int hardwareSettings(const Reading &original, HardwareSettings &settings);
int applyHardwareSettings(const Reading &original, const HardwareSettings &baseline, const HardwareSettings &desired, HardwareSettings &actual, int &verified);
int selectSlot(const Reading &original, int slot, Reading &selected);
bool canEditMapping(GamepadButton button, const Reading &reading);
int changeMapping(GamepadButton button, const Reading &original, Byte destination, Reading &verified);

enum class MappingAction { apply, restore };
int testMapping(GamepadButton button, const ProfileV31 &original, MappingAction action);
int readController(Query query, Reading &reading);
}
