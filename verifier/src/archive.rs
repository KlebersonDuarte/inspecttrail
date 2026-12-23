//! Reads only the exact ZIP layout that the server writes: stored entries, one after the other,
//! with nothing before, between or after them. Anything else could hide content from another reader.

use std::collections::BTreeMap;

const LOCAL_ENTRY: u32 = 0x0403_4b50;
const DIRECTORY_ENTRY: u32 = 0x0201_4b50;
const END: u32 = 0x0605_4b50;
const END_LENGTH: usize = 22;
const LOCAL_LENGTH: usize = 30;
const DIRECTORY_LENGTH: usize = 46;
const UTF8_NAME: u16 = 1 << 11;
const LEVEL_BITS: u16 = 0b110;
const REGULAR_FILE: u32 = 0o100644 << 16;

pub const MAXIMUM_BYTES: usize = 64 * 1024 * 1024;
const MAXIMUM_ENTRIES: usize = 60;

pub type Entries<'a> = BTreeMap<&'a str, &'a [u8]>;

pub struct Archive<'a> {
    pub entries: Entries<'a>,
    /// Without this another program would refuse a file that is accepted here.
    pub sums_match: bool,
}

pub fn read(package: &[u8]) -> Option<Archive<'_>> {
    if package.len() > MAXIMUM_BYTES {
        return None;
    }
    let end = package.len().checked_sub(END_LENGTH)?;
    let count = usize::from(u16_at(package, end + 10)?);
    let mut directory = u32_at(package, end + 16)? as usize;
    let directory_length = u32_at(package, end + 12)? as usize;
    if u32_at(package, end)? != END
        || u32_at(package, end + 4)? != 0
        || usize::from(u16_at(package, end + 8)?) != count
        || u16_at(package, end + 20)? != 0
        || count > MAXIMUM_ENTRIES
        || directory.checked_add(directory_length)? != end
    {
        return None;
    }

    let start_of_directory = directory;
    let mut position = 0;
    let mut entries = Entries::new();
    let mut sums_match = true;
    for _ in 0..count {
        if u32_at(package, directory)? != DIRECTORY_ENTRY
            || u32_at(package, directory + 42)? as usize != position
            || slice(package, directory + 32, 6)? != [0; 6]
            || !matches!(u32_at(package, directory + 38)?, 0 | REGULAR_FILE)
        {
            return None;
        }
        let name_length = usize::from(u16_at(package, directory + 28)?);
        let extra_length = usize::from(u16_at(package, directory + 30)?);
        let name = slice(package, directory + DIRECTORY_LENGTH, name_length)?;
        let size = u32_at(package, directory + 24)? as usize;

        // From the needed version to the length of the extra field, both headers have the same layout.
        if slice(package, directory + 6, 26)? != slice(package, position + 4, 26)? {
            return None;
        }
        let content = local_content(package, position, name, size)?;
        sums_match &= crc32(content) == u32_at(package, position + 14)?;
        if entries.insert(std::str::from_utf8(name).ok()?, content).is_some() {
            return None;
        }
        position += LOCAL_LENGTH + name_length + size;
        directory = directory.checked_add(DIRECTORY_LENGTH + name_length + extra_length)?;
    }
    (position == start_of_directory && directory == end).then_some(Archive { entries, sums_match })
}

fn local_content<'a>(package: &'a [u8], at: usize, name: &[u8], size: usize) -> Option<&'a [u8]> {
    let flags = u16_at(package, at.checked_add(6)?)?;
    let name_length = usize::from(u16_at(package, at + 26)?);
    let extra_length = usize::from(u16_at(package, at + 28)?);
    let is_plain = u32_at(package, at)? == LOCAL_ENTRY
        && flags & !(UTF8_NAME | LEVEL_BITS) == 0
        && u16_at(package, at + 8)? == 0
        && u32_at(package, at + 18)? as usize == size
        && u32_at(package, at + 22)? as usize == size
        && extra_length == 0
        && slice(package, at + LOCAL_LENGTH, name_length)? == name;
    if !is_plain {
        return None;
    }
    slice(package, at + LOCAL_LENGTH + name_length, size)
}

fn crc32(content: &[u8]) -> u32 {
    !content.iter().fold(u32::MAX, |crc, byte| {
        (0..8).fold(crc ^ u32::from(*byte), |crc, _| {
            (crc >> 1) ^ (0xEDB8_8320 & (crc & 1).wrapping_neg())
        })
    })
}

fn slice(bytes: &[u8], at: usize, length: usize) -> Option<&[u8]> {
    bytes.get(at..at.checked_add(length)?)
}

fn u16_at(bytes: &[u8], at: usize) -> Option<u16> {
    Some(u16::from_le_bytes(slice(bytes, at, 2)?.try_into().ok()?))
}

fn u32_at(bytes: &[u8], at: usize) -> Option<u32> {
    Some(u32::from_le_bytes(slice(bytes, at, 4)?.try_into().ok()?))
}
