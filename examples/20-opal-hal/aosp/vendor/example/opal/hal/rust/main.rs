//! main.rs - the opal HAL in Rust: the same behavior as ../default/service.cpp.

use binder::{BinderFeatures, ExceptionCode, Interface, Status, Strong};
use org_example_hardware_opal::aidl::org::example::hardware::opal::{
    IOpal::{BnOpal, IOpal, ERROR_HARDWARE},
    OpalInfo::OpalInfo,
    OpalMode::OpalMode,
};
use std::sync::Mutex;

const TEMPERATURE: &str = "/sys/class/opal/opal0/temperature";
const MODES: [OpalMode; 2] = [OpalMode::OFF, OpalMode::FULL];

/* [snippet:service] */
/// The service. Binder calls it from several threads: the type must be Sync, so the compiler
/// refuses a field that changes without a lock.
struct OpalService {
    mode: Mutex<OpalMode>,
}

impl Interface for OpalService {}

impl IOpal for OpalService {
    /// What the board has.
    fn getInfo(&self) -> binder::Result<OpalInfo> {
        Ok(OpalInfo { model: "opal-sim".into(), firmware: 7, modes: MODES.to_vec() })
    }

    /// Refuse a mode that is not in OpalInfo.modes.
    fn setMode(&self, mode: OpalMode) -> binder::Result<()> {
        if !MODES.contains(&mode) {
            return Err(Status::new_exception(ExceptionCode::UNSUPPORTED_OPERATION, None));
        }
        *self.mode.lock().unwrap() = mode;
        Ok(())
    }
    /* [/snippet] */

    /// Return the current mode.
    fn getMode(&self) -> binder::Result<OpalMode> {
        Ok(*self.mode.lock().unwrap())
    }

    /// One measurement.
    fn readTemperature(&self) -> binder::Result<i32> {
        if *self.mode.lock().unwrap() == OpalMode::OFF {
            return Err(Status::new_exception(ExceptionCode::ILLEGAL_STATE, None));
        }
        std::fs::read_to_string(TEMPERATURE)
            .ok()
            .and_then(|text| text.trim().parse().ok())
            .ok_or_else(|| Status::new_service_specific_error(ERROR_HARDWARE, None))
    }

    /// Several measurements.
    fn readTemperatures(&self, count: i32) -> binder::Result<Vec<i32>> {
        if !(1..=100).contains(&count) {
            return Err(Status::new_exception(ExceptionCode::ILLEGAL_ARGUMENT, None));
        }
        (0..count).map(|_| self.readTemperature()).collect()
    }
}

/* [snippet:main] */
/// Register the service, then give the main thread to Binder.
fn main() {
    binder::ProcessState::set_thread_pool_max_thread_count(0);
    let service = OpalService { mode: Mutex::new(OpalMode::OFF) };
    let opal: Strong<dyn IOpal> = BnOpal::new_binder(service, BinderFeatures::default());
    let instance = format!("{}/default", <BnOpal as IOpal>::get_descriptor());
    binder::add_service(&instance, opal.as_binder()).expect("cannot register the service");
    binder::ProcessState::join_thread_pool();
}
/* [/snippet] */
