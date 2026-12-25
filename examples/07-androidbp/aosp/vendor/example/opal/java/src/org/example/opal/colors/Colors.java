/* Colors.java - names of colors for the application */
package org.example.opal.colors;

/** Conversions of colors, without any dependency on the device. */
public final class Colors {
    private Colors() {}

    /** Write a color as #RRGGBB. */
    public static String toHex(int rgb) {
        return String.format("#%06x", rgb & 0xffffff);
    }
}
