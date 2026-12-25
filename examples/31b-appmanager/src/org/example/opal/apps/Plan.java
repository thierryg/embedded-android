/*
 * Plan.java - compare what is wanted with what exists, and list the steps between the two.
 *
 * The method build() only computes: it reads two values and returns a third one. It can be tested
 * without a device, shown to the user before anything happens, and executed again at any time:
 * when the device is in the desired state, the plan is empty.
 */
package org.example.opal.apps;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

final class Plan {
    /** The possible actions. */
    enum Kind { INSTALL, UPDATE, UNINSTALL, DISABLE, ENABLE, SUSPEND, RESUME }

    /** One action on one package. */
    record Step(Kind kind, Policy.Rule rule) {
        @Override
        public String toString() { return kind + " " + rule.name(); }
    }

    private Plan() { }

    /* [snippet:build] */
    /** Return the steps that lead from the inventory to the policy. */
    static List<Step> build(Policy policy, Map<String, Inventory.App> installed) {
        List<Step> steps = new ArrayList<>();
        for (Policy.Rule rule : policy.rules()) {
            Inventory.App app = installed.get(rule.name());
            if (app == null) {
                if (rule.wish() == Policy.Wish.REQUIRED) steps.add(new Step(Kind.INSTALL, rule));
                continue;       // absent: nothing to forbid, disable, or suspend
            }
            switch (rule.wish()) {
                case REQUIRED -> {
                    if (app.version() < rule.version()) steps.add(new Step(Kind.UPDATE, rule));
                    if (!app.enabled()) steps.add(new Step(Kind.ENABLE, rule));
                    if (app.suspended()) steps.add(new Step(Kind.RESUME, rule));
                }
                case FORBIDDEN -> {
                    // An application of the image cannot be removed: its partition is read-only.
                    if (!app.system()) steps.add(new Step(Kind.UNINSTALL, rule));
                    else if (app.enabled()) steps.add(new Step(Kind.DISABLE, rule));
                }
                case DISABLED -> { if (app.enabled()) steps.add(new Step(Kind.DISABLE, rule)); }
                case SUSPENDED -> { if (!app.suspended()) steps.add(new Step(Kind.SUSPEND, rule)); }
            }
        }
        return steps;
    }
    /* [/snippet] */
}
