# Security policy

Nudgely reads and changes your calendars and reminders, so security problems matter even though the app never connects to the internet.

## Reporting a vulnerability

Please **don't** open a public issue. Instead, report it privately through GitHub:

1. Go to the repository's **Security** tab.
2. Choose **Report a vulnerability**.
3. Describe the problem, how to reproduce it, and what an attacker could do with it.

You'll get a reply as soon as the maintainer can look at it. Once a fix is released you'll be credited in the release notes, unless you'd rather not be.

## What's in scope

- Anything that lets another app, a website, or a crafted calendar event read, change or delete calendar or reminder data it shouldn't.
- Opening a link or app the user didn't choose, for example through meeting-link detection or redirect unwrapping in event notes.
- Weakening the App Sandbox or entitlements.

## Supported versions

Only the latest release gets security fixes.
