/*
 * Main.java - the entry point: choose a demonstration by its name.
 */
package org.example.kt;

public class Main {
    /** Usage: Main suspend|structured|interop|java|kotlin */
    public static void main(String[] args) {
        switch (args.length > 0 ? args[0] : "") {
            case "suspend" -> SuspendKt.suspendDemo();
            case "structured" -> StructuredKt.structuredDemo();
            case "interop" -> InteropUse.demo();
            case "java" -> BenchJava.main(new String[0]);
            case "kotlin" -> BenchKotlinKt.main(new String[0]);
            default -> System.err.println("usage: Main suspend|structured|interop|java|kotlin");
        }
        System.exit(0);
    }
}
