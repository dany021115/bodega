//! bodega-lan: Bodega's rooms, a virtual LAN for LAN games with friends on
//! other networks. It reads JSON lines on standard input and writes JSON
//! lines on standard output.
//!
//! - Mac and Linux: installed set-user-ID root by Bodega.
//! - Windows (windows-rooms): started by the app as the user, and, with
//!   `--service`, the rooms' service. A Windows-subsystem program, so no
//!   console window opens; redirected standard input and output still work.
#![cfg_attr(windows, windows_subsystem = "windows")]

mod alias;
mod capture;
mod cmd;
mod helper;
mod iface;
mod parent;
mod pipe;
mod platform;
mod room;
mod service;
mod subnet;
mod switch;

use std::process::ExitCode;

fn main() -> ExitCode {
    match std::env::args().nth(1).as_deref() {
        Some("--version") => {
            println!("{}", env!("CARGO_PKG_VERSION"));
            ExitCode::SUCCESS
        }
        #[cfg(windows)]
        Some("--service") => service::run(),
        _ => helper::run(),
    }
}
