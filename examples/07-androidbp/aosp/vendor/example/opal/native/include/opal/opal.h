/* opal.h - interface of libopal, the library of a fictional LED controller */
#pragma once
#include <cstdint>

namespace opal {

/* Clamp a color to the range of the device: each of the three bytes is at most `max`. */
uint32_t clampColor(uint32_t rgb, uint8_t max);

}  // namespace opal
