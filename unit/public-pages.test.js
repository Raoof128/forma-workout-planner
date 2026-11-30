import test from "node:test";
import assert from "node:assert/strict";
import {
  deletionFailureMessage,
  deletionFailureOutcome,
  deletionTokenFromHash,
  forgetDeletionToken,
} from "../src/account/deletionLink.js";
import { isPublicPage, pageFromHash } from "../src/publicPages.js";
import { supportContact } from "../src/supportContact.js";
import { legalDocuments } from "../src/legal/content.js";

test("the deletion page reads only a well-formed token from its own route", () => {
  const token = "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6";
  assert.equal(deletionTokenFromHash(`#delete-account?token=${token}`), token);
  assert.equal(deletionTokenFromHash(`delete-account?token=${token}`), token);
  for (const hash of [
    "",
    "#delete-account",
    "#delete-account?token=",
    "#delete-account?token=a%3Cb",
    `#delete-account?token=${"a".repeat(257)}`,
    `#account?token=${token}`,
    `#delete-accounts?token=${token}`,
  ])
    assert.equal(deletionTokenFromHash(hash), null, hash);
});

test("routes ignore the query after the page name", () => {
  assert.equal(pageFromHash("#delete-account?token=abc"), "delete-account");
  assert.equal(pageFromHash("#privacy"), "privacy");
  assert.equal(pageFromHash(""), "");
});

test("legal, support and deletion pages are public; workspace pages are not", () => {
  for (const page of [
    "privacy",
    "terms",
    "support",
    "delete-account",
    "account-deleted",
  ])
    assert.equal(isPublicPage(page), true, page);
  for (const page of ["overview", "account", "history", "settings", ""])
    assert.equal(isPublicPage(page), false, page);
});

test("support contact comes from the Privacy Policy's Contact section", () => {
  const { paragraph, email } = supportContact();
  const blocks = legalDocuments.privacy.blocks;
  const heading = blocks.findIndex((block) => block.id === "contact");
  assert.ok(heading >= 0);
  assert.equal(paragraph, blocks[heading + 1].p);
  assert.match(email, /^[^\s@]+@[^\s@]+\.[A-Za-z]{2,}$/);
  assert.ok(paragraph.includes(`Email: ${email}.`));
  // The Terms name the same address, so Support cannot name a third one.
  const terms = legalDocuments.terms.blocks.map((block) => block.p ?? "");
  assert.ok(terms.some((text) => text.includes(email)));
});

test("a refused deletion is explained in FORMA's words", () => {
  assert.match(
    deletionFailureMessage({ status: 404, code: "INVALID_TOKEN" }),
    /expired, was already used/,
  );
  assert.match(deletionFailureMessage({ status: 401 }), /Sign in again/);
  assert.match(
    deletionFailureMessage({ status: 409, code: "account_changed" }),
    /different account/,
  );
  assert.match(deletionFailureMessage(new Error("x")), /could not be deleted/);
});

test("a refused confirmation is sorted into spent, sign in again, or retry", () => {
  assert.equal(
    deletionFailureOutcome({ status: 404, code: "INVALID_TOKEN" }),
    "spent",
  );
  assert.equal(deletionFailureOutcome({ status: 404 }), "spent");
  assert.equal(deletionFailureOutcome({ status: 401 }), "sign-in");
  assert.equal(
    deletionFailureOutcome({ status: 409, code: "account_changed" }),
    "sign-in",
  );
  assert.equal(deletionFailureOutcome({ status: 500 }), "retry");
  assert.equal(deletionFailureOutcome({ status: 429 }), "retry");
  assert.equal(deletionFailureOutcome(new TypeError("offline")), "retry");
});

test("forgetting the token replaces the history entry without the token", () => {
  const token = "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6";
  const calls = [];
  const history = {
    state: { kept: true },
    replaceState: (...args) => calls.push(args),
  };
  const location = {
    pathname: "/",
    search: "?x=1",
    hash: `#delete-account?token=${token}`,
  };
  assert.equal(forgetDeletionToken(location, history), true);
  assert.deepEqual(calls, [[{ kept: true }, "", "/?x=1#delete-account"]]);
  assert.equal(calls[0][2].includes(token), false);

  // Nothing to remove: history is left alone.
  for (const hash of ["#delete-account", "#account", ""]) {
    assert.equal(forgetDeletionToken({ ...location, hash }, history), false);
  }
  assert.equal(calls.length, 1);
});
