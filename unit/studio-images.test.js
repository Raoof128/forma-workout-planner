import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { cardImage, sessionBanner, studioImage } from "../src/studio.js";

test("every cover has matching local responsive cards with the declared widths", () => {
  for (const [index, name] of ["upper", "lower", "full"].entries()) {
    const path = "/images/studio/" + name;
    const card = cardImage(index);
    assert.equal(studioImage(index), path + ".webp");
    assert.equal(card.src, path + "-864.webp");
    assert.equal(
      card.srcSet,
      path + "-432.webp 432w, " + path + "-864.webp 864w",
    );
    for (const width of [432, 864]) {
      const bytes = readFileSync("public" + path + "-" + width + ".webp");
      assert.equal(bytes.toString("ascii", 8, 16), "WEBPVP8 ");
      // The VP8 frame header stores dimensions in the low 14 bits.
      assert.equal(bytes.readUInt16LE(26) & 0x3fff, width);
      assert.equal(bytes.readUInt16LE(28) & 0x3fff, (width * 2) / 3);
      assert.ok(bytes.length < (width === 432 ? 24576 : 81920));
    }
  }
});

test("untrusted routine image values can never become remote URLs or candidate lists", () => {
  for (const value of [
    null,
    undefined,
    -1,
    1.5,
    3,
    "1",
    [],
    {},
    "https://example.invalid/x.webp 2x",
  ]) {
    assert.deepEqual(cardImage(value), cardImage(0));
    assert.equal(studioImage(value), studioImage(0));
    assert.equal(sessionBanner(value), sessionBanner(0));
  }
});
