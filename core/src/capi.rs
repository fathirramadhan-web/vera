//! C ABI untuk dart:ffi. Semua string UTF-8, error dikembalikan sebagai JSON.

use std::ffi::{CStr, CString};
use std::os::raw::c_char;

fn c(s: &str) -> *mut c_char {
    CString::new(s).unwrap_or_else(|_| CString::new("").unwrap()).into_raw()
}

fn from_c(p: *const c_char) -> String {
    if p.is_null() { return String::new(); }
    unsafe { CStr::from_ptr(p).to_string_lossy().into_owned() }
}

#[no_mangle]
pub extern "C" fn vera_open(path: *const c_char) -> usize {
    let path = from_c(path);
    match crate::ffi::open_handle(&path) {
        Ok(h) => h,
        Err(e) => {
            eprintln!("vera_open: {e}");
            0
        }
    }
}

#[no_mangle]
pub unsafe extern "C" fn vera_close(handle: usize) {
    crate::ffi::close_handle(handle);
}

#[no_mangle]
pub extern "C" fn vera_call(handle: usize, method: *const c_char, args: *const c_char) -> *mut c_char {
    c(&crate::ffi::call(handle, &from_c(method), &from_c(args)))
}

#[no_mangle]
pub unsafe extern "C" fn vera_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        drop(CString::from_raw(ptr));
    }
}

#[no_mangle]
pub extern "C" fn vera_version() -> *mut c_char {
    c(env!("CARGO_PKG_VERSION"))
}
