/* opal.cpp - the implementation of libopal */
#include "opal/opal.h"

#include <algorithm>

namespace opal {

/* Clamp a color to the range of the device: each of the three bytes is at most `max`. */
uint32_t clampColor(uint32_t rgb, uint8_t max) {
    uint32_t result = 0;
    for (int shift = 0; shift < 24; shift += 8) {
        uint32_t channel = (rgb >> shift) & 0xff;
        result |= std::min<uint32_t>(channel, max) << shift;
    }
    return result;
}

}  // namespace opal
