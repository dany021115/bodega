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

/// What the helper says, and whether it ended well, for the first [line].
fn answer(line: &[u8]) -> (bool, String) {
    let mut child = Command::new(HELPER)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    child.stdin.take().unwrap().write_all(line).unwrap();
    let out = child.wait_with_output().unwrap();
    (out.status.success(), String::from_utf8(out.stdout).unwrap())
}

#[cfg(unix)]
#[test]
fn without_set_user_id_root_it_refuses_with_an_error_event() {
    let (ok, line) = answer(b"{\"cmd\":\"leave\"}\n");
    assert!(!ok);
    // As root (some CI containers) the helper refuses too, for another reason.
    assert!(
        line == "{\"event\":\"error\",\"error\":\"not-installed\"}\n"
            || line == "{\"event\":\"error\",\"error\":\"run-as-user\"}\n",
        "{line}"
    );
}

/// windows-rooms WR3: with no rooms' service, the room says so, as on Unix
/// when the helper isn't installed.
#[cfg(windows)]
#[test]
fn without_the_service_it_says_not_installed() {
    let (ok, line) =
        answer(b"{\"cmd\":\"open\",\"name\":\"Ana\",\"relay\":\"https://r.test./\"}\n");
    assert!(!ok);
    assert_eq!(line, "{\"event\":\"error\",\"error\":\"not-installed\"}\n");
}
