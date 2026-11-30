import assert from "node:assert/strict";
import { test } from "node:test";
import type { AuthEmail } from "../email.js";
import { renderAuthEmail } from "../email-template.js";

// Better Auth mails its delete-user callback, which completes only in a browser
// that already holds the member's session. The email must instead lead to a
// page that works signed out, and give the iPhone app something to paste.

const origin = "https://forma.example";
const token = "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6";
const message: AuthEmail = {
  kind: "delete-account",
  email: "member@example.test",
  url: `${origin}/api/auth/delete-user/callback?token=${token}&callbackURL=%2F`,
};

test("the deletion email links to the website's deletion page with the token in the fragment", () => {
  const rendered = renderAuthEmail(message, origin);
  const link = `${origin}/#delete-account?token=${token}`;
  assert.ok(rendered.text.includes(`Permanently delete account: ${link}`));
  assert.ok(rendered.html.includes(`href="${link}"`));
  // The session-bound API callback never reaches the member.
  assert.doesNotMatch(rendered.html, /\/api\/auth\//);
  assert.doesNotMatch(rendered.text, /\/api\/auth\//);
});

test("the deletion email shows the code and says how to finish in the app or a signed-in browser", () => {
  const rendered = renderAuthEmail(message, origin);
  assert.ok(rendered.text.includes(`Confirmation code: ${token}`));
  assert.match(rendered.html, new RegExp(`>${token}<`));
  for (const body of [rendered.text, rendered.html]) {
    assert.match(body, /FORMA iPhone app/);
    assert.match(body, /You, then Account, then Privacy &(amp;)? account/);
    assert.match(body, /Finish deletion from email/);
    assert.match(body, /paste this email.s link or the confirmation code/);
    assert.match(body, /asks you to sign in first, and then you confirm/);
    assert.match(body, /one hour/);
  }
});

test("the deletion email refuses a missing or unusual confirmation code", () => {
  for (const url of [
    `${origin}/api/auth/delete-user/callback`,
    `${origin}/api/auth/delete-user/callback?token=`,
    `${origin}/api/auth/delete-user/callback?token=a%3Cb`,
    `${origin}/api/auth/delete-user/callback?token=${"a".repeat(257)}`,
  ]) {
    assert.throws(
      () => renderAuthEmail({ ...message, url }, origin),
      /valid confirmation code/,
      url,
    );
  }
  // The origin and route checks still apply before the link is rewritten.
  assert.throws(
    () =>
      renderAuthEmail(
        {
          ...message,
          url: `https://attacker.example/api/auth/delete-user/callback?token=${token}`,
        },
        origin,
      ),
    /expected FORMA auth origin and route/,
  );
});
