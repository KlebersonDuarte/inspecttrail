//! Checks an evidence package without the database, the network or the code of the server.

mod archive;

use p256::PublicKey;
use p256::ecdsa::{Signature, VerifyingKey, signature::Verifier};
use p256::pkcs8::{DecodePublicKey, EncodePublicKey, LineEnding};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

use archive::Entries;
pub use archive::MAXIMUM_BYTES;

const REQUIRED: [&str; 5] = [
    "inspection.json",
    "inspection.sig",
    "device-key.pem",
    "receipt.json",
    "receipt.sig",
];

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Outcome {
    Authentic,
    Changed,
    Unreadable,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Step {
    ServerReceipt,
    Document,
    PhoneKey,
    PhoneSeal,
    Files,
}

impl Step {
    pub const ALL: [Self; 5] = [
        Self::ServerReceipt,
        Self::Document,
        Self::PhoneKey,
        Self::PhoneSeal,
        Self::Files,
    ];

    pub fn describe(self) -> &'static str {
        match self {
            Self::ServerReceipt => "The receipt was signed by the server",
            Self::Document => "The answers are the ones the server received",
            Self::PhoneKey => "The key belongs to the phone in the receipt",
            Self::PhoneSeal => "The phone sealed exactly these answers",
            Self::Files => "Every photo and signature is present and unchanged",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum InspectionResult {
    Passed,
    Failed,
}

#[derive(Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Report {
    pub outcome: Outcome,
    pub passed: Vec<Step>,
    pub failed: Option<Step>,
    pub inspection: Option<Summary>,
}

#[derive(Debug, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Summary {
    pub equipment_code: String,
    pub equipment_name: String,
    pub site_name: Option<String>,
    pub result: InspectionResult,
    pub finished_at: String,
    pub received_at: String,
    pub receipt: u64,
    pub files: usize,
    pub flags: Vec<String>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Document {
    inspection_id: String,
    device_key_sha256: String,
    equipment: Equipment,
    finished_at: String,
    result: InspectionResult,
    files: Vec<File>,
}

#[derive(Deserialize)]
struct Equipment {
    code: String,
    name: String,
    site: Option<Site>,
}

#[derive(Deserialize)]
struct Site {
    name: String,
}

#[derive(Deserialize)]
struct File {
    id: String,
    size: usize,
    sha256: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Receipt {
    sequence: u64,
    inspection_id: String,
    document_sha256: String,
    signature_sha256: String,
    device_key_sha256: String,
    received_at: String,
    #[serde(default)]
    flags: Vec<String>,
}

struct Package<'a> {
    entries: Entries<'a>,
    sums_match: bool,
    document: Document,
    receipt: Receipt,
}

impl<'a> Package<'a> {
    fn read(bytes: &'a [u8]) -> Option<Self> {
        let archive::Archive { entries, sums_match } = archive::read(bytes)?;
        if REQUIRED.iter().any(|name| !entries.contains_key(name)) {
            return None;
        }
        Some(Self {
            sums_match,
            document: serde_json::from_slice(entries["inspection.json"]).ok()?,
            receipt: serde_json::from_slice(entries["receipt.json"]).ok()?,
            entries,
        })
    }

    fn passes(&self, step: Step, server_key: &VerifyingKey) -> bool {
        match step {
            Step::ServerReceipt => is_signed(
                server_key,
                self.entries["receipt.json"],
                self.entries["receipt.sig"],
            ),
            Step::Document => {
                self.receipt.inspection_id == self.document.inspection_id
                    && self.receipt.document_sha256 == sha256(self.entries["inspection.json"])
            }
            Step::PhoneKey => self.phone_key().is_some(),
            Step::PhoneSeal => {
                self.receipt.signature_sha256 == sha256(self.entries["inspection.sig"])
                    && self.phone_key().is_some_and(|key| {
                        is_signed(
                            &key,
                            self.entries["inspection.json"],
                            self.entries["inspection.sig"],
                        )
                    })
            }
            Step::Files => self.has_exactly_its_files(),
        }
    }

    fn phone_key(&self) -> Option<VerifyingKey> {
        let pem = self.entries["device-key.pem"];
        let key = read_key(std::str::from_utf8(pem).ok()?)?;
        let public_key = PublicKey::from(&key);
        let hash = sha256(public_key.to_public_key_der().ok()?.as_bytes());
        (hash == self.document.device_key_sha256
            && hash == self.receipt.device_key_sha256
            && public_key.to_public_key_pem(LineEnding::LF).ok()?.as_bytes() == pem)
            .then_some(key)
    }

    fn has_exactly_its_files(&self) -> bool {
        let files = &self.document.files;
        self.entries.len() == REQUIRED.len() + files.len()
            && files.iter().all(|file| {
                self.entries
                    .get(format!("files/{}", file.id).as_str())
                    .is_some_and(|content| content.len() == file.size && sha256(content) == file.sha256)
            })
    }

    fn summarize(self) -> Summary {
        Summary {
            equipment_code: self.document.equipment.code,
            equipment_name: self.document.equipment.name,
            site_name: self.document.equipment.site.map(|site| site.name),
            result: self.document.result,
            finished_at: self.document.finished_at,
            received_at: self.receipt.received_at,
            receipt: self.receipt.sequence,
            files: self.document.files.len(),
            flags: self.receipt.flags,
        }
    }
}

/// Returns nothing when the key of the server is not a P-256 public key.
pub fn verify(package: &[u8], server_key: &str) -> Option<Report> {
    let server_key = read_key(server_key)?;
    let unreadable = Report {
        outcome: Outcome::Unreadable,
        passed: vec![],
        failed: None,
        inspection: None,
    };
    let Some(package) = Package::read(package) else {
        return Some(unreadable);
    };
    let mut passed = vec![];
    for step in Step::ALL {
        if !package.passes(step, &server_key) {
            return Some(Report {
                outcome: Outcome::Changed,
                passed,
                failed: Some(step),
                inspection: None,
            });
        }
        passed.push(step);
    }
    if !package.sums_match {
        return Some(unreadable);
    }
    Some(Report {
        outcome: Outcome::Authentic,
        passed,
        failed: None,
        inspection: Some(package.summarize()),
    })
}

fn read_key(pem: &str) -> Option<VerifyingKey> {
    VerifyingKey::from_public_key_pem(pem).ok()
}

fn is_signed(key: &VerifyingKey, content: &[u8], signature: &[u8]) -> bool {
    Signature::from_der(signature).is_ok_and(|signature| key.verify(content, &signature).is_ok())
}

fn sha256(content: &[u8]) -> String {
    Sha256::digest(content)
        .iter()
        .map(|byte| format!("{byte:02x}"))
        .collect()
}

#[cfg(target_arch = "wasm32")]
#[wasm_bindgen::prelude::wasm_bindgen(js_name = verifyPackage)]
pub fn verify_package(package: &[u8], server_key: &str) -> Option<String> {
    serde_json::to_string(&verify(package, server_key)?).ok()
}
