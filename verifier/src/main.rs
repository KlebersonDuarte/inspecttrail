use std::io::Read;
use std::process::ExitCode;

use inspecttrail_verifier::{InspectionResult, MAXIMUM_BYTES, Outcome, Report, Summary, verify};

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
                describe(inspection);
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

fn describe(inspection: &Summary) {
    let result = match inspection.result {
        InspectionResult::Passed => "passed",
        InspectionResult::Failed => "failed",
    };
    println!(
        "\n{:?} ({:?}), {result}, receipt {}",
        inspection.equipment_code, inspection.equipment_name, inspection.receipt
    );
    if let Some(site) = &inspection.site_name {
        println!("Site: {site:?}");
    }
    println!(
        "Finished at {:?} by the clock of the phone",
        inspection.finished_at
    );
    println!(
        "Received at {:?} by the clock of the server",
        inspection.received_at
    );
    for flag in &inspection.flags {
        println!("WARNING  {}", warning(flag));
    }
}

fn warning(flag: &str) -> String {
    let text = match flag {
        "duplicate_assignment" => "This assignment was already completed by another inspection.",
        "cancelled_assignment" => "The assignment was cancelled before this inspection arrived.",
        "reassigned" => "The assignment had moved to another technician.",
        "outdated_checklist" => "A newer version of the checklist already existed.",
        "inactive_equipment" => "The equipment was inactive when this inspection arrived.",
        "phone_clock_ahead" => "The clock of the phone was ahead of the server.",
        "phone_clock_changed" => "The clock of the phone went back during the inspection.",
        other => return format!("{other:?}"),
    };
    text.to_owned()
}

fn fail(message: &str) -> ExitCode {
    eprintln!("{message}");
    ExitCode::from(2)
}
