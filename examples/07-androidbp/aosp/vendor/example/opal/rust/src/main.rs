//! main.rs - opalctl: read or set the color of the LED through Binder

use binder::Strong;
use org_example_opal::aidl::org::example::opal::ILed::ILed;

/// opalctl RRGGBB sets the color, opalctl alone prints it.
fn main() {
    let led: Strong<dyn ILed> = binder::check_interface("org.example.opal.ILed/default")
        .expect("the service is not registered");
    if let Some(arg) = std::env::args().nth(1) {
        let color = opal_color::parse(&arg).expect("usage: opalctl [RRGGBB]");
        led.setColor(color).expect("setColor failed");
    }
    println!("{:06x}", led.getColor().expect("getColor failed"));
}
