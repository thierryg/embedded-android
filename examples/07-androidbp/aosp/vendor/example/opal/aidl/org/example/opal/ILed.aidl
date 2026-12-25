// ILed.aidl - interface of the fictional LED controller
package org.example.opal;

/** One LED with a color. */
@VintfStability
interface ILed {
    /** Set the color, 0xRRGGBB. The device may limit the intensity. */
    void setColor(int rgb);
    /** Return the color that is applied. */
    int getColor();
}
