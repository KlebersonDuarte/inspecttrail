use inspecttrail_verifier::{Outcome, Step, verify};
use p256::PublicKey;
use p256::ecdsa::{Signature, SigningKey, signature::Signer};
use p256::pkcs8::{EncodePublicKey, LineEnding};
use serde_json::{Value, json};
use sha2::{Digest, Sha256};

type Entries = Vec<(String, Vec<u8>)>;

fn key(seed: u8) -> SigningKey {
    SigningKey::from_slice(&[seed; 32]).unwrap()
}

fn public(key: &SigningKey) -> PublicKey {
    PublicKey::from(key.verifying_key())
}

fn pem(key: &SigningKey) -> String {
    public(key).to_public_key_pem(LineEnding::LF).unwrap()
}

fn hash(content: &[u8]) -> String {
    Sha256::digest(content)
        .iter()
        .map(|byte| format!("{byte:02x}"))
        .collect()
}

fn sign(key: &SigningKey, content: &[u8]) -> Vec<u8> {
    let signature: Signature = key.sign(content);
    signature.to_der().as_bytes().to_vec()
}

fn sealed(edit: impl Fn(&mut Value, &mut Value)) -> Entries {
    let (server, phone, photo) = (key(1), key(2), b"photo".to_vec());
    let phone_hash = hash(public(&phone).to_public_key_der().unwrap().as_bytes());
    let mut document = json!({
        "formatVersion": 2, "inspectionId": "i1", "deviceKeySha256": phone_hash,
        "equipment": {"id": "e1", "code": "EQ-000001", "name": "Extinguisher"},
        "finishedAt": "2026-12-23T12:00:00Z", "result": "passed", "answers": [],
        "files": [{"id": "f1", "size": photo.len(), "sha256": hash(&photo)}],
    });
    let mut receipt = json!({
        "sequence": 7, "inspectionId": "i1", "deviceKeySha256": phone_hash,
        "receivedAt": "2026-12-23T12:01:00Z",
    });
    edit(&mut document, &mut receipt);
    let document = document.to_string().into_bytes();
    let seal = sign(&phone, &document);
    receipt["documentSha256"] = hash(&document).into();
    receipt["signatureSha256"] = hash(&seal).into();
    let receipt = receipt.to_string().into_bytes();
    let receipt_signature = sign(&server, &receipt);
    vec![
        ("inspection.json".into(), document),
        ("inspection.sig".into(), seal),
        ("device-key.pem".into(), pem(&phone).into_bytes()),
        ("receipt.json".into(), receipt),
        ("receipt.sig".into(), receipt_signature),
        ("files/f1".into(), photo),
    ]
}

fn authentic() -> Entries {
    sealed(|_, _| {})
}

fn crc32(content: &[u8]) -> u32 {
    let mut crc = u32::MAX;
    for byte in content {
        crc ^= u32::from(*byte);
        for _ in 0..8 {
            crc = if crc & 1 == 1 {
                (crc >> 1) ^ 0xEDB8_8320
            } else {
                crc >> 1
            };
        }
    }
    !crc
}

fn zip(entries: &Entries) -> Vec<u8> {
    let (mut package, mut directory) = (vec![], vec![]);
    for (name, content) in entries {
        let offset = package.len() as u32;
        let size = (content.len() as u32).to_le_bytes();
        let name_length = (name.len() as u16).to_le_bytes();
        let shared = [
            &[20, 0, 0, 0, 0, 0, 0, 0, 0, 0][..],
            &crc32(content).to_le_bytes(),
            &size,
            &size,
            &name_length,
            &[0, 0],
        ]
        .concat();
        package.extend([b"PK\x03\x04", &shared[..], name.as_bytes(), content].concat());
        directory.extend(
            [
                b"PK\x01\x02\x14\x00",
                &shared[..],
                &[0; 10],
                &offset.to_le_bytes(),
                name.as_bytes(),
            ]
            .concat(),
        );
    }
    let count = (entries.len() as u16).to_le_bytes();
    let start = (package.len() as u32).to_le_bytes();
    let length = (directory.len() as u32).to_le_bytes();
    [
        package,
        directory,
        [
            b"PK\x05\x06\0\0\0\0",
            &count[..],
            &count,
            &length,
            &start,
            &[0, 0],
        ]
        .concat(),
    ]
    .concat()
}

fn check(package: &[u8]) -> (Outcome, Option<Step>) {
    let report = verify(package, &pem(&key(1))).unwrap();
    (report.outcome, report.failed)
}

fn replace(entries: &mut Entries, name: &str, content: impl Into<Vec<u8>>) {
    entries.iter_mut().find(|entry| entry.0 == name).unwrap().1 = content.into();
}

const UNREADABLE: (Outcome, Option<Step>) = (Outcome::Unreadable, None);

fn changed(step: Step) -> (Outcome, Option<Step>) {
    (Outcome::Changed, Some(step))
}

#[test]
fn authentic_package_is_accepted_and_described() {
    let report = verify(&zip(&authentic()), &pem(&key(1))).unwrap();
    assert_eq!(report.outcome, Outcome::Authentic);
    assert_eq!(report.passed, Step::ALL);
    let inspection = report.inspection.unwrap();
    assert_eq!((inspection.receipt, inspection.files), (7, 1));
    assert_eq!(inspection.equipment_code, "EQ-000001");
    assert_eq!(inspection.site_name, None);
}

#[test]
fn any_changed_byte_is_noticed() {
    let original = authentic();
    for (index, (name, content)) in original.iter().enumerate() {
        for position in 0..content.len() {
            let mut entries = original.clone();
            entries[index].1[position] ^= 1;
            let (outcome, _) = check(&zip(&entries));
            assert_ne!(outcome, Outcome::Authentic, "{name} at {position}");
        }
    }
}

#[test]
fn first_failed_step_is_named() {
    let mut document = authentic();
    let text = String::from_utf8(document[0].1.clone())
        .unwrap()
        .replace("passed", "failed");
    replace(&mut document, "inspection.json", text);
    assert_eq!(check(&zip(&document)), changed(Step::Document));

    let mut photo = authentic();
    replace(&mut photo, "files/f1", "other");
    assert_eq!(check(&zip(&photo)), changed(Step::Files));

    let mut seal = authentic();
    let forged = sign(&key(3), &seal[0].1);
    replace(&mut seal, "inspection.sig", forged);
    assert_eq!(check(&zip(&seal)), changed(Step::PhoneSeal));

    let mut phone = authentic();
    replace(&mut phone, "device-key.pem", pem(&key(3)));
    assert_eq!(check(&zip(&phone)), changed(Step::PhoneKey));
}

#[test]
fn everything_signed_again_by_someone_else_is_refused() {
    let mut entries = authentic();
    let forged = sign(&key(9), &entries[3].1);
    replace(&mut entries, "receipt.sig", forged);
    assert_eq!(check(&zip(&entries)), changed(Step::ServerReceipt));
    assert_eq!(
        verify(&zip(&authentic()), &pem(&key(9))).unwrap().failed,
        Some(Step::ServerReceipt)
    );
}

#[test]
fn receipt_of_another_inspection_is_refused() {
    let entries = sealed(|_, receipt| receipt["inspectionId"] = "i2".into());
    assert_eq!(check(&zip(&entries)), changed(Step::Document));
}

#[test]
fn missing_and_extra_files_are_refused() {
    let mut missing = authentic();
    missing.pop();
    assert_eq!(check(&zip(&missing)), changed(Step::Files));

    let mut extra = authentic();
    extra.push(("files/f2".into(), b"hidden".to_vec()));
    assert_eq!(check(&zip(&extra)), changed(Step::Files));

    let repeated = sealed(|document, _| {
        let file = document["files"][0].clone();
        document["files"].as_array_mut().unwrap().push(file);
    });
    assert_eq!(check(&zip(&repeated)), changed(Step::Files));

    for index in 0..5 {
        let mut entries = authentic();
        entries.remove(index);
        assert_eq!(check(&zip(&entries)), UNREADABLE);
    }
}

#[test]
fn ambiguous_archives_are_refused() {
    let package = zip(&authentic());
    let mut repeated = authentic();
    repeated.push(repeated[5].clone());
    assert_eq!(check(&zip(&repeated)), UNREADABLE);

    assert_eq!(check(&[&package[..], b"x"].concat()), UNREADABLE);
    assert_eq!(check(&[b"x", &package[..]].concat()), UNREADABLE);
    assert_eq!(check(&[&package[..], &package[..]].concat()), UNREADABLE);

    let mut compressed = package.clone();
    compressed[8] = 8;
    assert_eq!(check(&compressed), UNREADABLE);
    let mut encrypted = package.clone();
    encrypted[6] = 1;
    assert_eq!(check(&encrypted), UNREADABLE);
}

fn edit_first_directory_entry(package: &[u8], offset: usize, value: &[u8]) -> Vec<u8> {
    let mut edited = package.to_vec();
    let start = package.windows(4).position(|part| part == b"PK\x01\x02").unwrap() + offset;
    edited[start..start + value.len()].copy_from_slice(value);
    edited
}

#[test]
fn directory_that_describes_other_content_is_refused() {
    let package = zip(&authentic());
    for (offset, value) in [(10, &[8, 0][..]), (16, &[1, 2, 3, 4]), (20, &[5, 0, 0, 0])] {
        let edited = edit_first_directory_entry(&package, offset, value);
        assert_eq!(check(&edited), UNREADABLE, "directory at {offset}");
    }
}

#[test]
fn content_that_other_readers_refuse_or_extract_as_a_link_is_refused() {
    let package = zip(&authentic());
    let mut wrong_sum = edit_first_directory_entry(&package, 16, &[1, 2, 3, 4]);
    wrong_sum[14..18].copy_from_slice(&[1, 2, 3, 4]);
    assert_eq!(check(&wrong_sum), UNREADABLE);

    let symbolic_link = edit_first_directory_entry(&package, 38, &0xA1ED_0000u32.to_le_bytes());
    assert_eq!(check(&symbolic_link), UNREADABLE);
}

#[test]
fn second_name_in_the_directory_is_refused() {
    let other_name = [&b"up\x0b\x00\x01\0\0\0\0"[..], b"photo2"].concat();
    let mut package = zip(&authentic());
    let end = package.len() - 22;
    let last_entry = end - 46 - "files/f1".len();
    package[last_entry + 30] = other_name.len() as u8;
    let length = u32::from_le_bytes(package[end + 12..end + 16].try_into().unwrap());
    package[end + 12..end + 16].copy_from_slice(&(length + other_name.len() as u32).to_le_bytes());
    package.splice(end..end, other_name);
    assert_eq!(check(&package), UNREADABLE);
}

#[test]
fn text_around_the_phone_key_is_refused() {
    for changed_pem in [
        format!("This phone was stolen\n{}", pem(&key(2))),
        format!("{}\n", pem(&key(2))),
        pem(&key(2)).replace('\n', "\r\n"),
    ] {
        let mut entries = authentic();
        replace(&mut entries, "device-key.pem", changed_pem);
        assert_eq!(check(&zip(&entries)), changed(Step::PhoneKey));
    }
}

#[test]
fn result_with_another_spelling_is_not_described() {
    for result in ["Passed", "PASSED", " passed", "approved"] {
        let entries = sealed(|document, _| document["result"] = result.into());
        assert_eq!(check(&zip(&entries)), UNREADABLE, "{result}");
    }
}

#[test]
fn site_sealed_by_the_phone_is_reported() {
    let entries = sealed(|document, _| document["equipment"]["site"] = json!({"id": "s1", "name": "Harbor"}));
    let report = verify(&zip(&entries), &pem(&key(1))).unwrap();
    assert_eq!(report.inspection.unwrap().site_name.unwrap(), "Harbor");
}

#[test]
fn warnings_of_the_server_are_reported() {
    let entries = sealed(|_, receipt| receipt["flags"] = json!(["phone_clock_ahead", "future"]));
    let report = verify(&zip(&entries), &pem(&key(1))).unwrap();
    assert_eq!(report.inspection.unwrap().flags, ["phone_clock_ahead", "future"]);
}

#[test]
fn cut_or_damaged_archives_never_crash() {
    let package = zip(&authentic());
    for length in 0..package.len() {
        assert_eq!(check(&package[..length]), UNREADABLE);
    }
    for position in 0..package.len() {
        let mut damaged = package.clone();
        damaged[position] = 0xFF;
        check(&damaged);
    }
    assert_eq!(check(b"<html>Welcome</html>"), UNREADABLE);
}

#[test]
fn wrong_server_key_is_reported() {
    assert!(verify(&zip(&authentic()), "not a key").is_none());
}

#[test]
fn package_written_by_the_server_is_accepted() {
    let package = include_bytes!("data/evidence.zip");
    let key = include_str!("data/server.pem");
    assert_eq!(verify(package, key).unwrap().outcome, Outcome::Authentic);

    let answer = br#""value":"fail""#;
    let position = package
        .windows(answer.len())
        .position(|part| part == answer)
        .unwrap();
    let mut changed = package.to_vec();
    changed[position + 9..position + 13].copy_from_slice(b"pass");
    assert_eq!(verify(&changed, key).unwrap().failed, Some(Step::Document));
}
