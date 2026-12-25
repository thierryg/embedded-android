/* opal_test.cpp - unit test of libopal */
#include <gtest/gtest.h>

#include "opal/opal.h"

/* Only the channels above the limit change. */
TEST(OpalTest, ClampsEachChannel) {
    EXPECT_EQ(0xc80a00u, opal::clampColor(0xff0a00, 200));
    EXPECT_EQ(0x000000u, opal::clampColor(0xffffff, 0));
}
