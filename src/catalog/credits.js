const creditFields = [
  "title",
  "url",
  "author",
  "license",
  "licenseUrl",
  "modified",
];

// Aliases keep their own catalogue record even when the instructions come
// from a replacement guide. A different attribution can share the same URL.
export function separateRecordSource(record, instructions) {
  if (!record) return null;
  const same =
    instructions &&
    creditFields.every(
      (key) => (record[key] ?? null) === (instructions[key] ?? null),
    );
  return same ? null : record;
}

export function creditURL(value) {
  if (typeof value !== "string" || !/^https?:\/\/[^/\\]/i.test(value))
    return null;
  try {
    const url = new URL(value);
    if (!url.hostname || url.username || url.password) return null;
    return url.href;
  } catch {
    // A broken source address must leave the visible credit intact.
    return null;
  }
}
