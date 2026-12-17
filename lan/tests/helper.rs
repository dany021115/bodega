//! The helper as Bodega runs it, without root.

use std::{
    io::Write,
    process::{Command, Stdio},
};

const HELPER: &str = env!("CARGO_BIN_EXE_bodega-lan");

#[test]
fn version_prints_the_crate_version() {
    let out = Command::new(HELPER).arg("--version").output().unwrap();
    assert_eq!(
        String::from_utf8(out.stdout).unwrap().trim(),
        env!("CARGO_PKG_VERSION")
    );
}

#[test]
fn without_set_user_id_root_it_refuses_with_an_error_event() {
    let mut child = Command::new(HELPER)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    child
        .stdin
        .take()
        .unwrap()
        .write_all(b"{\"cmd\":\"leave\"}\n")
        .unwrap();
    let out = child.wait_with_output().unwrap();
    assert!(!out.status.success());
    let line = String::from_utf8(out.stdout).unwrap();
    // As root (some CI containers) the helper refuses too, for another reason.
    assert!(
        line == "{\"event\":\"error\",\"error\":\"not-installed\"}\n"
            || line == "{\"event\":\"error\",\"error\":\"run-as-user\"}\n",
        "{line}"
    );
}
