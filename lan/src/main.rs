//! bodega-lan: Bodega's rooms, a virtual LAN for LAN games with friends on
//! other networks. Installed set-user-ID root by Bodega; it reads JSON lines
//! on standard input and writes JSON lines on standard output.

mod alias;
mod capture;
mod cmd;
mod helper;
mod iface;
mod platform;
mod room;
mod subnet;
mod switch;

use std::process::ExitCode;

fn main() -> ExitCode {
    if std::env::args().nth(1).as_deref() == Some("--version") {
        println!("{}", env!("CARGO_PKG_VERSION"));
        return ExitCode::SUCCESS;
    }
    helper::run()
}
