import { expect, test } from "@playwright/test";
import {
  deferred,
  fixtureState,
  installAccountRoutes,
} from "./accounts-frontend-audit.helpers.js";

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
  // RA3-01: the page cannot know the account was not deleted elsewhere.
  await expect(
    page.getByText(/this link works only in a browser that is signed in/),
  ).toBeVisible();
  await expect(page.getByText(/Nothing has been deleted/)).toHaveCount(0);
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

// REVIEW-auth-r2 RA2-01, RA2-02, RA2-07. The server's answers are stubbed, so
// the token here need not be a real one.
test("a signed-in deletion page keeps its token out of history and never overclaims", async ({
  browser,
}) => {
  const context = await browser.newContext();
  try {
    const page = await context.newPage();
    const email = `public-delete-held-${stamp()}@example.test`;
    await registerVerifyAndSignIn(page, "Held Token Member", email);
    const token = "k3v9q0w8e7r6t5y4u3i2o1p0a9s8d7f6";
    const confirmation = page.getByRole("heading", {
      name: "Delete your FORMA account?",
    });

    // RA2-01: the token leaves the address as soon as the signed-in page
    // shows, so leaving by the app's own navigation and coming Back finds no
    // token in that history entry.
    await page.goto(`/#delete-account?token=${token}`);
    await expect(confirmation).toBeVisible();
    await expect(page).toHaveURL(/#delete-account$/);
    await clickMainNavigation(page, "Account");
    await page.goBack();
    await expect(page).toHaveURL(/#delete-account$/);
    expect(page.url()).not.toContain(token);
    await expect(
      page.getByRole("heading", { name: "This deletion link is incomplete" }),
    ).toBeVisible();

    // RA2-07: a spent link's message does not follow a newer link opened in
    // the same tab.
    await page.route("**/api/auth/delete-user", (route) =>
      route.fulfill({
        status: 400,
        contentType: "application/json",
        body: JSON.stringify({ code: "INVALID_TOKEN", message: "Invalid" }),
      }),
    );
    await page.goto(`/#delete-account?token=${token}`);
    await page
      .getByRole("button", { name: "Permanently delete account" })
      .click();
    await expect(
      page.getByRole("heading", { name: "This link can no longer be used" }),
    ).toBeVisible();
    const newer = "n3w3rt0k3nn3w3rt0k3nn3w3rt0k3n12";
    await page.evaluate((value) => {
      window.location.hash = `delete-account?token=${value}`;
    }, newer);
    await expect(confirmation).toBeVisible();
    await expect(page.getByText(/This link has expired/)).toHaveCount(0);
    await expect(page).toHaveURL(/#delete-account$/);
    await page.unroute("**/api/auth/delete-user");

    // RA2-02: the request is sent but no reply arrives. The page cannot tell
    // whether the account was deleted and must not say it was not.
    await page.route("**/api/auth/delete-user", (route) =>
      route.abort("failed"),
    );
    await page
      .getByRole("button", { name: "Permanently delete account" })
      .click();
    await expect(
      page.getByText(/can’t tell whether your account was deleted/),
    ).toBeVisible();
    await expect(page.getByText(/could not be deleted/)).toHaveCount(0);
    await page.unroute("**/api/auth/delete-user");

    // The retry finds the session gone, as it would be after a deletion that
    // did go through: no screen says nothing was deleted.
    await page.route("**/api/auth/delete-user", (route) =>
      route.fulfill({
        status: 401,
        contentType: "application/json",
        body: JSON.stringify({ code: "UNAUTHORIZED", message: "Unauthorized" }),
      }),
    );
    await page.route("**/api/auth/get-session", (route) =>
      route.fulfill({
        status: 200,
        contentType: "application/json",
        body: "null",
      }),
    );
    await page
      .getByRole("button", { name: "Permanently delete account" })
      .click();
    await expect(
      page.getByRole("heading", {
        name: "FORMA couldn’t confirm the deletion",
      }),
    ).toBeVisible();
    await expect(page.getByText(/Nothing has been deleted/)).toHaveCount(0);
    expect(page.url()).not.toContain(token);
    expect(page.url()).not.toContain(newer);

    // RA3-01: opening the same emailed link again in this tab keeps the
    // unknown outcome instead of saying nothing was deleted.
    await page.evaluate((value) => {
      window.location.hash = `delete-account?token=${value}`;
    }, newer);
    await expect(
      page.getByRole("heading", {
        name: "FORMA couldn’t confirm the deletion",
      }),
    ).toBeVisible();
    await expect(page.getByText(/Nothing has been deleted/)).toHaveCount(0);
  } finally {
    await context.close();
  }
});

for (const status of [200, 503]) {
  test(`a late deletion reply (${status}) leaves another page and the old link alone`, async ({
    page,
    baseURL,
  }) => {
    const state = fixtureState();
    await installAccountRoutes(page, state, baseURL);
    const started = deferred();
    const reply = deferred();
    await page.route("**/api/auth/delete-user", async (route) => {
      started.resolve();
      await reply.promise;
      await route.fulfill({
        status,
        json: status === 200 ? { success: true } : { error: "unavailable" },
      });
    });

    await page.goto("/#delete-account?token=synthetic-first-link");
    const confirm = page.getByRole("button", {
      name: "Permanently delete account",
    });
    await expect(confirm).toBeEnabled();
    await expect(page).toHaveURL(/#delete-account$/);
    await confirm.click();
    await started.promise;
    await page.evaluate(() => {
      window.location.hash = "support";
    });
    await expect(page.getByRole("heading", { name: "Support" })).toBeVisible();
    const sessionReads = () =>
      state.requests.filter(({ path }) => path === "/api/auth/get-session")
        .length;
    const beforeReply = sessionReads();
    if (status === 200) state.signedIn = false;
    const response = page.waitForResponse("**/api/auth/delete-user");
    reply.resolve();
    await (await response).finished();
    if (status === 200) {
      await expect.poll(sessionReads).toBeGreaterThan(beforeReply);
    }
    await page.evaluate(() => new Promise(requestAnimationFrame));
    await expect(page).toHaveURL(/#support$/);
    await page.goBack();
    await expect(page).toHaveURL(/#delete-account$/);
    await expect(
      page.getByRole("heading", { name: "This deletion link is incomplete" }),
    ).toBeVisible();
  });
}

test("a late reply from an earlier deletion link leaves the newer confirmation alone", async ({
  page,
  baseURL,
}) => {
  await installAccountRoutes(page, fixtureState(), baseURL);
  const firstStarted = deferred();
  const firstReply = deferred();
  const newerStarted = deferred();
  const newerReply = deferred();
  const newerToken = "synthetic-newer-link";
  await page.route("**/api/auth/delete-user", async (route) => {
    const { token } = route.request().postDataJSON();
    if (token === "synthetic-first-link") {
      firstStarted.resolve();
      await firstReply.promise;
      await route.fulfill({ status: 400, json: { code: "INVALID_TOKEN" } });
    } else {
      newerStarted.resolve(token);
      await newerReply.promise;
      await route.fulfill({ status: 429, json: { code: "RATE_LIMITED" } });
    }
  });

  await page.goto("/#delete-account?token=synthetic-first-link");
  const confirm = page.getByRole("button", {
    name: "Permanently delete account",
  });
  await expect(page).toHaveURL(/#delete-account$/);
  await confirm.click();
  await firstStarted.promise;
  await page.evaluate((token) => {
    window.location.hash = `delete-account?token=${token}`;
  }, newerToken);
  await expect(page).toHaveURL(/#delete-account$/);
  await expect(confirm).toBeEnabled();
  await confirm.click();
  expect(await newerStarted.promise).toBe(newerToken);

  const response = page.waitForResponse(
    (result) =>
      result.url().endsWith("/api/auth/delete-user") && result.status() === 400,
  );
  firstReply.resolve();
  await (await response).finished();
  await page.evaluate(() => new Promise(requestAnimationFrame));
  await expect(confirm).toBeDisabled();
  await expect(page).toHaveURL(/#delete-account$/);
  newerReply.resolve();
  await expect(page.getByRole("alert")).toHaveText(
    "Too many requests. Wait a minute and try again.",
  );
  await expect(confirm).toBeEnabled();
});

test("a deletion confirmation and its late reply stay with the original member", async ({
  page,
  baseURL,
}) => {
  const state = fixtureState();
  await installAccountRoutes(page, state, baseURL);
  const started = deferred();
  const reply = deferred();
  await page.route("**/api/auth/delete-user", async (route) => {
    started.resolve();
    await reply.promise;
    await route.fulfill({ json: { success: true } });
  });

  await page.goto("/#delete-account?token=synthetic-original-member");
  const confirm = page.getByRole("button", {
    name: "Permanently delete account",
  });
  await expect(page).toHaveURL(/#delete-account$/);
  await confirm.click();
  await started.promise;

  state.user = {
    ...state.user,
    id: "mem_replacement",
    email: "replacement@example.test",
  };
  await page.evaluate(() => window.dispatchEvent(new Event("focus")));
  const incomplete = page.getByRole("heading", {
    name: "This deletion link is incomplete",
  });
  await expect(incomplete).toBeVisible();
  await expect(confirm).toHaveCount(0);

  const sessionReads = () =>
    state.requests.filter(({ path }) => path === "/api/auth/get-session")
      .length;
  const beforeReply = sessionReads();
  reply.resolve();
  await expect.poll(sessionReads).toBeGreaterThan(beforeReply);
  await expect(page).toHaveURL(/#delete-account$/);
  await expect(incomplete).toBeVisible();
});

test("the same member can retry a held deletion link after signing back in", async ({
  page,
  baseURL,
}) => {
  const state = fixtureState();
  await installAccountRoutes(page, state, baseURL);
  await page.route("**/api/auth/delete-user", (route) =>
    route.fulfill({ status: 429, json: { code: "RATE_LIMITED" } }),
  );
  await page.goto("/#delete-account?token=synthetic-same-member");
  const confirm = page.getByRole("button", {
    name: "Permanently delete account",
  });
  await expect(confirm).toBeEnabled();
  await expect(page).toHaveURL(/#delete-account$/);

  state.signedIn = false;
  await page.evaluate(() => window.dispatchEvent(new Event("focus")));
  await expect(
    page.getByRole("heading", {
      name: "Sign in to finish deleting your account",
    }),
  ).toBeVisible();
  await expect(page).toHaveURL(/#delete-account$/);

  state.signedIn = true;
  await page.evaluate(() => window.dispatchEvent(new Event("focus")));
  await expect(confirm).toBeEnabled();
  await expect(page).toHaveURL(/#delete-account$/);
  const retry = page.waitForRequest("**/api/auth/delete-user");
  await confirm.click();
  expect((await retry).postDataJSON().token).toBe("synthetic-same-member");
  await expect(
    page.getByText("Too many requests. Wait a minute and try again."),
  ).toBeVisible();
});
