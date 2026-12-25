/*
 * VtsHalOpalTargetTest.cpp - the tests that every implementation of IOpal must pass.
 *
 * They only use the interface: no test may depend on one hardware. In the source tree,
 * "atest VtsHalOpalTargetTest" runs them; here, the Makefile compiles them with the NDK.
 */
#include <aidl/org.example.hardware.opal.h>
#include <aidl/org/example/hardware/opal/IOpal.h>
#include <android/binder_manager.h>
#include <gtest/gtest.h>

#include <algorithm>
#include <string>
#include <vector>

using namespace aidl::org::example::hardware::opal;

/* The names of the instances that the manifests of the device declare. */
static std::vector<std::string> declaredInstances() {
    std::vector<std::string> names;
    AServiceManager_forEachDeclaredInstance(
            IOpal::descriptor, &names, [](const char* instance, void* context) {
                static_cast<std::vector<std::string>*>(context)->push_back(
                        std::string(IOpal::descriptor) + "/" + instance);
            });
    return names;
}

/* [snippet:fixture] */
/* One run of the tests for each declared instance. */
class OpalTest : public testing::TestWithParam<std::string> {
 protected:
    std::shared_ptr<IOpal> opal;
    OpalInfo info;
    int32_t version = 0;

    /* A declared HAL must start: waitForService() asks init for it, and waits. */
    void SetUp() override {
        ndk::SpAIBinder binder(AServiceManager_waitForService(GetParam().c_str()));
        opal = IOpal::fromBinder(binder);
        ASSERT_NE(opal, nullptr);
        ASSERT_TRUE(opal->getInfo(&info).isOk());
        ASSERT_TRUE(opal->getInterfaceVersion(&version).isOk());
    }

    /* Leave the device as it was. */
    void TearDown() override {
        if (opal) opal->setMode(OpalMode::OFF);
    }
};
/* [/snippet] */

/* The model is not empty, and OFF is always supported. */
TEST_P(OpalTest, InfoIsValid) {
    EXPECT_FALSE(info.model.empty());
    EXPECT_NE(std::find(info.modes.begin(), info.modes.end(), OpalMode::OFF), info.modes.end());
}

/* Every mode either works or gives the documented error. */
TEST_P(OpalTest, ModesFollowInfo) {
    for (OpalMode mode : ndk::enum_range<OpalMode>()) {
        bool supported =
                std::find(info.modes.begin(), info.modes.end(), mode) != info.modes.end();
        ndk::ScopedAStatus status = opal->setMode(mode);
        EXPECT_EQ(status.getExceptionCode(), supported ? EX_NONE : EX_UNSUPPORTED_OPERATION)
                << toString(mode);
        OpalMode current;
        ASSERT_TRUE(opal->getMode(&current).isOk());
        if (supported) EXPECT_EQ(current, mode);
    }
}

/* No measurement when the sensor is off. */
TEST_P(OpalTest, NoMeasurementWhenOff) {
    int32_t temperature;
    ASSERT_TRUE(opal->setMode(OpalMode::OFF).isOk());
    EXPECT_EQ(opal->readTemperature(&temperature).getExceptionCode(), EX_ILLEGAL_STATE);
}

/* A plausible temperature: between -60 and 150 degrees. */
TEST_P(OpalTest, ReadTemperature) {
    int32_t temperature = 0;
    ASSERT_TRUE(opal->setMode(info.modes.back()).isOk());
    ndk::ScopedAStatus status = opal->readTemperature(&temperature);
    ASSERT_TRUE(status.isOk()) << status.getDescription();
    EXPECT_GT(temperature, -60000);
    EXPECT_LT(temperature, 150000);
}

/* [snippet:version] */
/* A method of version 2. The tests are compiled with the last version of the interface, and
 * run on devices whose HAL has the version 1. */
TEST_P(OpalTest, ReadTemperatures) {
    std::vector<int32_t> temperatures;
    if (version < 2) {
        EXPECT_EQ(opal->readTemperatures(3, &temperatures).getStatus(),
                  STATUS_UNKNOWN_TRANSACTION);
        GTEST_SKIP() << "this HAL has the version " << version;
    }
    ASSERT_TRUE(opal->setMode(info.modes.back()).isOk());
    ASSERT_TRUE(opal->readTemperatures(3, &temperatures).isOk());
    EXPECT_EQ(temperatures.size(), 3u);
    EXPECT_EQ(opal->readTemperatures(0, &temperatures).getExceptionCode(), EX_ILLEGAL_ARGUMENT);
}
/* [/snippet] */

GTEST_ALLOW_UNINSTANTIATED_PARAMETERIZED_TEST(OpalTest);
/* One run for each instance of the manifest, with a name that GoogleTest accepts. */
INSTANTIATE_TEST_SUITE_P(Opal, OpalTest, testing::ValuesIn(declaredInstances()),
                         [](const auto& param) {
                             std::string name = param.param.substr(param.param.find('/') + 1);
                             std::replace_if(name.begin(), name.end(),
                                             [](char c) { return !isalnum(c); }, '_');
                             return name;
                         });
