/// Versioned clipboard history persisted as JSON through injected file services.

///|
pub const HISTORY_SCHEMA_VERSION : Int32 = 1

///|
pub const HISTORY_DEFAULT_LIMIT : Int32 = 16

///|
pub const HISTORY_MAX_LIMIT : Int32 = 64

///|
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct ClipboardHistorySnapshot {
  schema_version : Int32
  entries : Array[String]
}

///|
pub extend ClipboardHistorySnapshot with @moonbitlang/core/json.FromJson::{
  from_json,
}

///|
pub extend ClipboardHistorySnapshot with Debug::{to_repr}

///|
pub extend ClipboardHistorySnapshot with Eq::{not_equal, equal}

///|
pub extend ClipboardHistorySnapshot with ToJson::{to_json}

///|
pub fn clamp_history_limit(value : Int32) -> Int32 {
  if value < 1 {
    1
  } else if value > HISTORY_MAX_LIMIT {
    HISTORY_MAX_LIMIT
  } else {
    value
  }
}

///|
fn append_unique_history(
  entries : Array[String],
  text : String,
  limit : Int32,
) -> Array[String] {
  let normalized_limit = clamp_history_limit(limit)
  let updated : Array[String] = []
  if text.trim().to_owned() != "" {
    updated.push(text)
  }
  for entry in entries {
    if updated.length() < normalized_limit &&
      entry.trim().to_owned() != "" &&
      entry != text {
      updated.push(entry)
    }
  }
  updated
}

/// Add one nonblank clipboard value at the front, move duplicates to the front,
/// and drop anything beyond `limit`.
pub fn history_add(
  entries : Array[String],
  text : String,
  limit : Int32,
) -> Array[String] {
  append_unique_history(entries, text, limit)
}

/// Merge a freshly restored file ahead of entries captured while the file read
/// was in flight, preserving newest-first order and the same deduplication.
pub fn history_merge(
  current : Array[String],
  loaded : Array[String],
  limit : Int32,
) -> Array[String] {
  let normalized_limit = clamp_history_limit(limit)
  let merged : Array[String] = []
  for entry in current {
    if merged.length() < normalized_limit &&
      entry.trim().to_owned() != "" &&
      !merged.contains(entry) {
      merged.push(entry)
    }
  }
  for entry in loaded {
    if merged.length() < normalized_limit &&
      entry.trim().to_owned() != "" &&
      !merged.contains(entry) {
      merged.push(entry)
    }
  }
  merged
}

///|
pub fn encode_history(entries : Array[String]) -> String {
  let snapshot : ClipboardHistorySnapshot = {
    schema_version: HISTORY_SCHEMA_VERSION,
    entries: entries.copy(),
  }
  ToJson::to_json(snapshot).stringify()
}

/// Tolerant decode: malformed JSON, wrong schema versions, and oversized or
/// duplicate entries fall back to `None`/a normalized bounded list.
pub fn decode_history(text : String) -> ClipboardHistorySnapshot? {
  let payload = @json.parse(text) catch { _ => return None }
  let version : Int32 = match payload {
    Object(fields) =>
      match fields.get("schema_version") {
        Some(Number(raw, ..)) => raw.to_int()
        _ => return None
      }
    _ => return None
  }
  if version != HISTORY_SCHEMA_VERSION {
    return None
  }
  let snapshot : ClipboardHistorySnapshot = try {
    @json.from_json(payload)
  } catch {
    _ => return None
  }
  Some({
    schema_version: HISTORY_SCHEMA_VERSION,
    entries: history_merge([], snapshot.entries, HISTORY_DEFAULT_LIMIT),
  })
}

///|
pub fn preview_text(text : String, limit : Int32) -> String {
  let normalized = text
    .replace_all(old="\r", new=" ")
    .replace_all(old="\n", new=" ")
    .trim()
    .to_owned()
  let chars = normalized.to_array()
  let max_chars = if limit < 1 {
    1
  } else {
    limit
  }
  if chars.length() <= max_chars {
    normalized
  } else {
    let builder = StringBuilder()
    for ch in chars[0:max_chars] {
      builder.write_char(ch)
    }
    builder.write_string("...")
    builder.to_string()
  }
}
