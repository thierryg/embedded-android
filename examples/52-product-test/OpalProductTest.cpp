/*
 * OpalProductTest.cpp - acceptance tests of a product, with GoogleTest.
 *
 * They verify decisions of the product (type of build, keys, SELinux, services, free space), not
 * code. The program runs alone, or as a module of Trade Federation (see OpalProductTest.config).
 */
#include <dlfcn.h>
#include <gtest/gtest.h>
#include <sys/statvfs.h>
#include <sys/system_properties.h>

#include <fstream>
#include <string>

/* Return the value of a property, or an empty string. */
static std::string property(const char* name) {
    char value[PROP_VALUE_MAX] = "";
    __system_property_get(name, value);
    return value;
}

// [snippet:tests]
TEST(OpalBuild, IsForUsers) {
    EXPECT_EQ("user", property("ro.build.type")) << "a userdebug build gives root to everybody";
}

TEST(OpalBuild, IsSignedWithOurKeys) {
    EXPECT_EQ("release-keys", property("ro.build.tags")) << "the test keys of AOSP are public";
}

TEST(OpalSecurity, SelinuxEnforces) {
    int enforce = 0;
    std::ifstream("/sys/fs/selinux/enforce") >> enforce;
    EXPECT_EQ(1, enforce);
}

TEST(OpalSecurity, AdbNeedsAnAuthorization) {
    if (property("ro.build.type") != "user") GTEST_SKIP() << "only for the user build";
    EXPECT_EQ("1", property("ro.adb.secure"));
}

TEST(OpalStorage, DataIsNotFull) {
    struct statvfs data;
    ASSERT_EQ(0, statvfs("/data", &data)) << strerror(errno);
    EXPECT_GT(data.f_bavail * 100 / data.f_blocks, 20u) << "percentage of /data that is free";
}
// [/snippet]

// [snippet:services]
/* One test for each name of the list at the end: the report says which service is missing. */
class OpalService : public testing::TestWithParam<const char*> {};

/* servicemanager forgets a service when its process dies: a registered service is alive. The
   test does not call it: SELinux forbids most calls from the user shell to a HAL. */
TEST_P(OpalService, IsRegistered) {
    void* library = dlopen("libbinder_ndk.so", RTLD_NOW);       // a function of the platform
    auto check = reinterpret_cast<void* (*)(const char*)>(
        dlsym(library, "AServiceManager_checkService"));
    ASSERT_TRUE(check);
    EXPECT_TRUE(check(GetParam()) != nullptr) << GetParam() << " is missing";
}

INSTANTIATE_TEST_SUITE_P(Product, OpalService, testing::Values(
    "SurfaceFlinger",
    "android.hardware.graphics.composer3.IComposer/default",
    "android.hardware.power.IPower/default",
    "org.example.opal.IOpal/default"));
// [/snippet]

/* Run all tests; --gtest_filter, --gtest_output... are options of GoogleTest. */
int main(int argc, char** argv) {
    testing::InitGoogleTest(&argc, argv);
    return RUN_ALL_TESTS();
}
