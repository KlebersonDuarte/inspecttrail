use std::io::Read;
use std::process::ExitCode;

use inspecttrail_verifier::{MAXIMUM_BYTES, Outcome, Report, verify};

const USAGE: &str = "Usage: inspecttrail-verify --server-key <key.pem> <package.zip>

Exit codes: 0 authentic, 1 changed, 2 not possible to verify.";

fn main() -> ExitCode {
    let arguments: Vec<_> = std::env::args().skip(1).collect();
    let [option, key, package] = arguments.as_slice() else {
        return fail(USAGE);
    };
    if option != "--server-key" {
        return fail(USAGE);
    }
    let Some(key) = read(key).and_then(|bytes| String::from_utf8(bytes).ok()) else {
        return fail(&format!("Could not read the server key {key}"));
    };
    let Some(package) = read(package) else {
        return fail(&format!("Could not read the package {package}"));
    };
    match verify(&package, &key) {
        Some(report) => show(&report),
        None => fail("The server key is not a P-256 public key."),
    }
}

fn read(path: &str) -> Option<Vec<u8>> {
    let mut content = vec![];
    let file = std::fs::File::open(path).ok()?;
    file.take(MAXIMUM_BYTES as u64 + 1)
        .read_to_end(&mut content)
        .ok()?;
    Some(content)
}

fn show(report: &Report) -> ExitCode {
    for step in &report.passed {
        println!("ok      {}", step.describe());
    }
    if let Some(step) = report.failed {
        println!("FAILED  {}", step.describe());
    }
    match report.outcome {
        Outcome::Authentic => {
            if let Some(inspection) = &report.inspection {
                println!(
                    "\n{:?} ({:?}), {}, finished at {}, receipt {}",
                    inspection.equipment_code,
                    inspection.equipment_name,
                    inspection.result,
                    inspection.finished_at,
                    inspection.receipt
                );
            }
            println!("AUTHENTIC: nothing changed after the inspection was sealed.");
            ExitCode::SUCCESS
        }
        Outcome::Changed => {
            println!("\nCHANGED: this package is not the evidence that the server received.");
            ExitCode::from(1)
        }
        Outcome::Unreadable => fail("This is not an evidence package, or it is damaged."),
    }
}

fn fail(message: &str) -> ExitCode {
    eprintln!("{message}");
    ExitCode::from(2)
}
