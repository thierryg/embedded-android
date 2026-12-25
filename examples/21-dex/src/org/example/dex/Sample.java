/*
 * Sample.java - a small class with one element of every kind that the DEX tables describe:
 * strings, fields, a constructor, a static and a virtual method, a call to another class.
 */
package org.example.dex;

/** A counter with a name. */
public class Sample {
    static final String GREETING = "Hello, DEX";
    private final String name;
    private int count;

    /** Create the counter NAME. */
    public Sample(String name) {
        this.name = name;
    }

    /** Add STEP to the counter and return the new value. */
    public int add(int step) {
        count += step;
        return count;
    }

    /** Return the text that describes the counter. */
    @Override
    public String toString() {
        return name + "=" + count;
    }

    /** Return the smallest of two values: the four instructions printed in the book. */
    static int min(int a, int b) {
        return a < b ? a : b;
    }

    /** Entry point, for app_process. */
    public static void main(String[] args) {
        Sample sample = new Sample(GREETING);
        for (String arg : args) {
            sample.add(min(arg.length(), 10));
        }
        System.out.println(sample);
    }
}
