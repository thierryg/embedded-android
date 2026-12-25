/* bus.cpp - the common part, with a feature flag */
#include <org_example_opal_flags.h>

namespace opal {
const char* busName();
/* Number of steps of a transition, according to the flag smooth_transitions. */
int transitionSteps() { return org::example::opal::flags::smooth_transitions() ? 16 : 1; }
}  // namespace opal
