//! Every crate the helper ships is under a license GPL-3.0-or-later can take.

use std::process::Command;

/// Licenses that GPL-3.0 code can include.
const ALLOWED: &[&str] = &[
    "MIT",
    "MIT-0",
    "Apache-2.0",
    "Apache-2.0 WITH LLVM-exception",
    "BSD-2-Clause",
    "BSD-3-Clause",
    "ISC",
    "Zlib",
    "Unicode-3.0",
    "Unicode-DFS-2016",
    "CC0-1.0",
    "Unlicense",
    "BSL-1.0",
    "MPL-2.0",
    "CDLA-Permissive-2.0",
    "GPL-3.0-or-later",
    "LGPL-2.1-or-later",
];

/// Whether an SPDX expression allows use under one of [ALLOWED]: every
/// `AND` part needs one allowed `OR` choice.
fn allowed(expression: &str) -> bool {
    let expression = expression.replace(['(', ')'], " ").replace('/', " OR ");
    expression.split(" AND ").all(|part| {
        part.split(" OR ")
            .any(|choice| ALLOWED.contains(&choice.trim()))
    })
}

#[test]
fn expressions_are_read() {
    assert!(allowed("MIT OR Apache-2.0"));
    assert!(allowed("(MIT OR Apache-2.0) AND Unicode-3.0"));
    assert!(allowed("MIT/Apache-2.0"));
    assert!(!allowed("BUSL-1.1"));
    assert!(!allowed("MIT AND SSPL-1.0"));
}

/// The resolved dependency graph for [platform], from `cargo metadata`.
fn metadata(platform: &str) -> serde_json::Value {
    let out = Command::new(env!("CARGO"))
        .args([
            "metadata",
            "--format-version",
            "1",
            "--locked",
            "--filter-platform",
            platform,
        ])
        .current_dir(env!("CARGO_MANIFEST_DIR"))
        .output()
        .expect("cargo metadata runs");
    assert!(
        out.status.success(),
        "{}",
        String::from_utf8_lossy(&out.stderr)
    );
    serde_json::from_slice(&out.stdout).unwrap()
}

/// What the helper ships for, whichever this test runs on.
const PLATFORMS: [&str; 4] = [
    "aarch64-apple-darwin",
    "x86_64-unknown-linux-gnu",
    "x86_64-pc-windows-msvc",
    "aarch64-pc-windows-msvc",
];

#[test]
fn every_dependency_is_gpl_compatible() {
    for platform in PLATFORMS {
        let metadata = metadata(platform);
        // Only what the resolver keeps: normal dependencies of this platform.
        let used: Vec<&str> = metadata["resolve"]["nodes"]
            .as_array()
            .unwrap()
            .iter()
            .map(|n| n["id"].as_str().unwrap())
            .collect();
        let bad: Vec<String> = metadata["packages"]
            .as_array()
            .unwrap()
            .iter()
            .filter(|p| used.contains(&p["id"].as_str().unwrap()))
            .filter_map(|p| {
                let license = p["license"].as_str().unwrap_or("none");
                (!allowed(license)).then(|| format!("{} {}: {license}", p["name"], p["version"]))
            })
            .collect();
        assert!(
            bad.is_empty(),
            "{platform}: not GPL-3.0-compatible: {bad:#?}"
        );
    }
}

/// `tun-rs` vendors Wintun's DLL, whose license doesn't fit the GPL; it is
/// built in only with `wintun-embed` (windows-rooms WR9).
#[test]
fn wintun_is_never_built_in() {
    for platform in PLATFORMS {
        let metadata = metadata(platform);
        let tun = metadata["resolve"]["nodes"]
            .as_array()
            .unwrap()
            .iter()
            .find(|n| n["id"].as_str().unwrap().contains("tun-rs"))
            .expect("tun-rs is a dependency");
        let features = tun["features"].as_array().unwrap();
        assert!(
            !features.iter().any(|f| f == "wintun-embed"),
            "{platform}: {features:?}"
        );
    }
}
