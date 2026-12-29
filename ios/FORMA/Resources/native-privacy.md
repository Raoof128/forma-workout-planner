# Privacy on this iPhone

Version 1.2 · 30 December 2026

FORMA for iPhone is a workout planner that works on its own and can
optionally sign in to a FORMA account. Without an account it keeps your training
on the iPhone. With one, your name, email address and workout records are also
sent to, and stored in, that account so they match the FORMA website. This is a
readable copy of the notice the app shows under You, Privacy & your data.

## Without an account

Your routines, sets, workout history, notes, display name and training
preferences are stored in the app's local workspace. Guest training does not
sync to a FORMA account. Session Cut runs on this iPhone. You can still choose
to use Apple Watch, save a workout to Apple Health or export a file.
The app includes no advertising, tracking or analytics SDK and requests no location, camera,
microphone, contacts or photo-library permission. Exercise search runs on the
device.

## With a FORMA account

Signing in is optional and uses the same account as the FORMA website. When you
create an account or sign in, the app sends FORMA's account service:

- your email address, display name and password (to sign you in; the password is
  never stored on the iPhone);
- then your workout records: routines, workouts, sets, notes, profile and
  preferences. These may include health-related information, which you consent to
  when you create the account.

They travel over an encrypted HTTPS connection (the app allows no insecure
connections) to a service operated by Raouf Abedini and hosted with Cloudflare and
DigitalOcean, which may process them outside Australia, mainly in the United
States. FORMA uses them to provide your account and to send essential account
emails. There is no advertising, tracking or analytics, signed in or not.

### Your session on this iPhone

While you are signed in, the app keeps your FORMA session cookies in the iPhone
Keychain, readable only on this device after first unlock. They are not included
in device backups, are not shared with other apps, and are deleted when you sign
out or the session ends (at most 30 days after you sign in). The account appears
in the website's list of active sessions, where you can end it, and under
Security in the app.

### Syncing and the saved copy

Each change is saved on the iPhone first and then sent to your account. Changes
made offline wait and send later. While signed in, the app keeps a saved copy of
your account's training in its own storage so it works offline, in a separate file
for each account on a shared iPhone.

Signing out leaves that copy on the iPhone, with any changes not yet sent, ready
for your next sign-in. "Sign out and remove from this iPhone" deletes it (offered
when nothing is waiting to be sent). Deleting the app removes it too.

If the account changes somewhere else while the iPhone holds unsent changes, the
app does not choose for you: you can export your unsent changes and reload the
account's copy, or keep this iPhone's copy.

### Bringing the training from this iPhone

Training recorded on this iPhone before signing in is never merged into an account
automatically. "Bring your phone training" shows the counts, asks you to save a
copy of your account's current data first and to confirm, and then replaces your
account's training with this iPhone's, as the website's import does. FORMA
remembers on this iPhone which account did this, so the same training is not
offered to a second account.

### Coach access

Signed in, you can create a coach token under You, Account, Security, Coach
access, to let a coaching tool or AI assistant you choose reach your training
without your password. Nothing is shared until you create a token and give it to
a tool.

- A read-only token reads a summary: your display name, weekly goal and training
  days, routines, any workout in progress, workouts from a period of up to one
  year with their notes, personal bests, weekly totals and how many workouts you
  have logged in total.
- A full-access token can also read your full training records, including
  notes, and add, change or delete routines, workouts, history and notes,
  profile details and your schedule.
- No token can see your email address or reach your password, sign-ins, 2-step
  verification or account.
- Apple Watch health measurements (heart rate and active energy summaries) are
  never shared through coach tokens, and a coach token cannot add or change
  them. If a full-access token deletes a whole workout, that workout's summary
  is deleted with it.

The tool's provider handles what it receives under its own terms and privacy
policy, possibly outside Australia. Tokens expire after 90 days. Revoke one at
any time under Coach access and it stops working straight away. Revoking does not
delete what a tool has already received.

### Deleting your account

You can request account deletion in the app (You, Account, Privacy & account).
FORMA emails a confirmation link, and your account and active workout data are
removed when you confirm. Operational backups follow the service retention
schedule. Deleting your account does not delete backup files you already
exported, workouts your Apple Watch already saved to Apple Health (delete those
in the Health app), or the training recorded on this iPhone without an account.

## Apple Watch and Apple Health

With your permission, Apple Watch can save workouts to Apple Health and read
and save heart rate and active energy. Linking the recording to an iPhone
workout is a separate choice. After a confirmed save, FORMA can keep duration,
average and highest heart rate, and active energy in that workout’s history.
A signed-in account syncs this summary for your history and progress on the
website. Guest summaries stay with your local workouts unless you export them
or choose to bring them into an account. Importing guest training that contains
Watch summaries asks for separate approval.

Individual readings stay in Apple Health. Discarding the Watch recording keeps
no summary. Manage permissions in the Health app. Training on iPhone only
needs no Health permission.

## Training widgets

Widget sharing starts off for each training space. Enable it in You to share a
small read-only snapshot with FORMA’s own widget extension: next routine name
and identifier, exercise count and estimated time, active workout name and saved
set counts, and
weekly workout totals and trained days. The main database stays private. The
snapshot contains no email, credentials, notes, full history or Health readings.
It uses complete file protection and is excluded from backups. Widget content
hides while locked and does not mirror to Mac. System scheduling means cached
widgets can take time to refresh after reset, account switching or revocation.
Remove the widget if immediate withdrawal from the screen is needed. Widget
links open the app; they do not log sets or start Health recordings.

## Workout on the Lock Screen

While a workout is in progress, FORMA can show a Live Activity on the Lock Screen
and in the Dynamic Island: the workout and current exercise names, set counts,
elapsed time and rest timers. The names are hidden where the system hides
sensitive content. It is created on this iPhone, contains no notes, account
details or heart rate, and sends nothing anywhere. It ends when the workout
finishes or is discarded, and you can turn it off with Show workout on Lock
Screen in You.

## Local protection

The workspace uses the iPhone's file protection and is excluded from automatic
device backup by the app. The only exception is a small note that lets the app finish or
discard an Apple Watch recording after a restart: random identifiers and, at most,
when you asked to finish or discard, with no measurements. It is kept in the app's
settings, which are included in device backups. This is not a claim of end-to-end encryption or a
guarantee against access on an unlocked or compromised device. Deleting the app,
losing the device or resetting local training data can remove the only copy of
training recorded without an account. Export a backup if you want to keep a
separate copy.

Session Print draws an image on your iPhone from the number of sets and
completed sets for each exercise. If you share the image, it includes the
artwork, exercise count and set totals. It omits names, dates, weights, notes
and Watch readings. Anyone you share it with can keep a copy.

Export is an action you choose. A backup may contain all your training records
and notes. The Files or sharing destination you select may copy it to iCloud,
another cloud provider or another person. Their handling of that copy is outside
FORMA's control. Signing out, deleting your account or resetting FORMA does not
delete exported files.

Opening an external support, source or legal link connects to the relevant
website or email application, which may process ordinary network or contact
information. FORMA does not automatically attach your workout data. Please avoid
including medical details in support messages unless you intend to share them.

## Policies and contact

The FORMA Privacy Policy (version 1.5) and Terms of Use (version 1.1), shown on
the FORMA website, also govern your account.
FORMA is operated by Raouf Abedini in Sydney, New South Wales, Australia. For
privacy questions, contact raoof.r12@gmail.com.
