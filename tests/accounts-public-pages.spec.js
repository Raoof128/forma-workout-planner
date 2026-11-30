import { expect, test } from "@playwright/test";

// The App Store Privacy Policy and Support URLs must render whatever the
// account API is doing, and an emailed deletion link must work in a browser
// that is not signed in (it used to answer with the API's bare JSON 404).

const emailSink = "http://127.0.0.1:3002/emails";
const password = "FORMA-local-test-passphrase-2026";
const stamp = () => `${Date.now()}-${Math.random().toString(16).slice(2)}`;

async function clickMainNavigation(page, name) {
  const item = page.getByRole("button", { name, exact: true });
  const toggle = page.getByRole("button", { name: "Toggle navigation" });
  await expect
    .poll(async () => (await item.isVisible()) || (await toggle.isVisible()))
    .toBe(true);
  if (
    (await toggle.isVisible()) &&
    (await toggle.getAttribute("aria-expanded")) !== "true"
  ) {
    await toggle.click();
  }
  await item.scrollIntoViewIfNeeded();
  await item.click();
}

async function emailOfKind(request, email, kind) {
  await expect
    .poll(async () => {
      const response = await request.get(
        `${emailSink}?email=${encodeURIComponent(email)}`,
      );
      const messages = response.ok() ? await response.json() : [];
      return messages.some((message) => message.kind === kind);
    })
    .toBe(true);
  const response = await request.get(
    `${emailSink}?email=${encodeURIComponent(email)}`,
  );
  return (await response.json())
    .filter((message) => message.kind === kind)
    .at(-1);
}

async function getSessionUser(page) {
  return page.evaluate(async () => {
    const response = await fetch("/api/auth/get-session", {
      credentials: "same-origin",
      cache: "no-store",
    });
    return (await response.json())?.user || null;
  });
}

async function registerVerifyAndSignIn(page, name, email) {
  await page.goto("/");
  await clickMainNavigation(page, "Account");
  await page.getByRole("button", { name: /create account/i }).click();
  await page.getByLabel("Display name").fill(name);
  await page.getByLabel("Email address").fill(email);
  await page.getByLabel(/^Password/).fill(password);
  await page
    .getByRole("checkbox", { name: /agree to the Terms of Use/i })
    .check();
  await page
    .getByRole("checkbox", { name: /consent to FORMA storing/i })
    .check();
  await page
    .getByRole("button", { name: "Create account", exact: true })
    .click();
  const message = await emailOfKind(page.request, email, "verify-email");
  await page.goto(message.url);
  await signIn(page, email);
}

async function signIn(page, email) {
  await page.goto("/");
  await clickMainNavigation(page, "Account");
  await page.getByLabel("Email address").fill(email);
  await page.getByLabel(/^Password/).fill(password);
  await page.getByRole("button", { name: "Sign in", exact: true }).click();
  await expect.poll(() => getSessionUser(page)).toBeTruthy();
}

test("legal and support pages render while the session check fails", async ({
  page,
}) => {
  await page.route("**/api/auth/get-session", (route) =>
    route.fulfill({
      status: 503,
      contentType: "application/json",
      body: '{"error":"unavailable"}',
    }),
  );
  for (const [hash, title] of [
    ["privacy", "Privacy Policy"],
    ["terms", "Terms of Use"],
    ["support", "Support"],
  ]) {
    await page.goto(`/#${hash}`);
    await expect(
      page.getByRole("heading", { level: 1, name: title, exact: true }),
    ).toBeVisible();
    await expect(
      page.getByText("Your account session could not be checked."),
    ).toHaveCount(0);
  }
  await expect(
    page.getByRole("link", { name: "Email FORMA support" }),
  ).toHaveAttribute("href", /^mailto:[^@\s]+@[^@\s]+\?subject=/);
  const links = page.getByRole("navigation", { name: "Support and policies" });
  await links.getByRole("link", { name: "Privacy", exact: true }).click();
  await expect(
    page.getByRole("heading", { level: 1, name: "Privacy Policy" }),
  ).toBeVisible();
  // A workspace page still waits for the session check.
  await page.goto("/#history");
  await expect(
    page.getByText("Your account session could not be checked."),
  ).toBeVisible();
});

test("a deletion link opened without a session asks the member to sign in", async ({
  page,
}) => {
  await page.goto("/#delete-account?token=abcdefghijklmnopqrstuvwxyz012345");
  await expect(
    page.getByRole("heading", {
      level: 1,
      name: "Sign in to finish deleting your account",
    }),
  ).toBeVisible();
  await expect(page.getByText("Nothing has been deleted yet.")).toBeVisible();
  await expect(page.getByText(/FAILED_TO_GET_USER_INFO|not_found/)).toHaveCount(
    0,
  );
  await page.goto("/#delete-account");
  await expect(
    page.getByRole("heading", {
      level: 1,
      name: "This deletion link is incomplete",
    }),
  ).toBeVisible();
});

test("a member signs in from the deletion link, confirms, and sees the account deleted", async ({
  browser,
}) => {
  const email = `public-delete-${stamp()}@example.test`;
  const requesting = await browser.newContext();
  const finishing = await browser.newContext();
  try {
    // Ask for deletion in one browser.
    const first = await requesting.newPage();
    await registerVerifyAndSignIn(first, "Deletion Member", email);
    const memberId = (await getSessionUser(first)).id;
    const requested = await first.evaluate(
      async ({ memberId, password }) => {
        const response = await fetch("/api/auth/delete-user", {
          method: "POST",
          credentials: "same-origin",
          headers: {
            "Content-Type": "application/json",
            "X-Forma-Member": memberId,
          },
          body: JSON.stringify({ password }),
        });
        return response.status;
      },
      { memberId, password },
    );
    expect(requested).toBe(200);
    const mail = await emailOfKind(first.request, email, "delete-account");
    const token = new URL(mail.url).searchParams.get("token");
    expect(token).toBeTruthy();

    // Open the emailed page in a browser with no session.
    const page = await finishing.newPage();
    await page.goto(`/#delete-account?token=${token}`);
    await expect(
      page.getByRole("heading", {
        name: "Sign in to finish deleting your account",
      }),
    ).toBeVisible();
    await page.getByRole("button", { name: "Sign in", exact: true }).click();
    await page.getByLabel("Email address").fill(email);
    await page.getByLabel(/^Password/).fill(password);
    await page.getByRole("button", { name: "Sign in", exact: true }).click();
    await expect.poll(() => getSessionUser(page)).toBeTruthy();
    await page.goto(`/#delete-account?token=${token}`);
    await expect(
      page.getByRole("heading", { name: "Delete your FORMA account?" }),
    ).toBeVisible();
    // Nothing is deleted until the member confirms.
    expect(await getSessionUser(page)).toBeTruthy();
    await page
      .getByRole("button", { name: "Permanently delete account" })
      .click();
    await expect(
      page.getByRole("heading", { name: "Your account has been deleted" }),
    ).toBeVisible();
    await expect(page).toHaveURL(/#account-deleted$/);
    await expect.poll(() => getSessionUser(page)).toBeNull();
    // The account cannot be signed in to again.
    const signInAgain = await page.evaluate(
      async ({ email, password }) =>
        (
          await fetch("/api/auth/sign-in/email", {
            method: "POST",
            credentials: "same-origin",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ email, password }),
          })
        ).status,
      { email, password },
    );
    expect(signInAgain).toBe(401);
  } finally {
    await requesting.close();
    await finishing.close();
  }
});
