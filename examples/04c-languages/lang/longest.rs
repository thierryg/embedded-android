// longest.rs: Rust, without its standard library, so that the compiler of a Linux distribution
// is enough. With `rustup target add x86_64-linux-android`, or in AOSP, `std` is available and
// the crate `jni` gives safe types instead of raw pointers.
#![no_std]
use core::{ffi::c_void, panic::PanicInfo};

/// The number of steps from n to 1.
fn steps(mut n: i64) -> i64 {
    let mut count = 0;
    while n != 1 {
        n = if n % 2 == 0 { n / 2 } else { 3 * n + 1 };
        count += 1;
    }
    count
}

// [snippet:rust]
/// Returns start * 1000 + steps for the longest chain that starts below limit.
#[no_mangle]
pub extern "system" fn Java_org_example_polyglot_Natives_rust(
    _env: *mut c_void, _class: *mut c_void, limit: i32) -> i64 {
    let (mut best, mut most) = (0, 0);
    for start in 1..i64::from(limit) {
        let count = steps(start);
        if count > most {
            (best, most) = (start, count);
        }
    }
    best * 1000 + most
}
// [/snippet]

/// Called when an assertion fails; a program without `std` must say what happens then.
#[panic_handler]
fn panic(_info: &PanicInfo) -> ! {
    loop {}
}
