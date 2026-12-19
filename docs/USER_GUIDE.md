# Nudgely: getting started

Nudgely is a calendar that lives in your Mac's menu bar. It shows what's next, gets you into meetings on time, and helps you protect the time between them. It uses the calendars already on your Mac, so there's no account to make. Nothing you do in Nudgely leaves your Mac.

You need macOS 14 (Sonoma) or later.

---

## 1. Install it

Nudgely needs a Mac with **Apple silicon** (M1 or later) and macOS 14 or later; it doesn't run on Intel Macs.

**With Homebrew:**

```bash
brew tap cihatyildiz/tap
brew trust cihatyildiz/tap      # Homebrew 7 and later
brew install --cask nudgely
```

`brew upgrade --cask nudgely` installs new versions, and `brew uninstall --cask nudgely` removes it (add `--zap` to remove its settings too). Then skip to step 3.

**Or download it:**

1. Download the latest `Nudgely-<version>-apple-silicon.dmg` from the [Releases page](https://github.com/cihatyildiz/nudgely/releases/latest) and open it.
2. Drag **Nudgely** onto the **Applications** folder in the window that opens, then eject the disk image.
3. Open it. Nudgely is signed and notarized by Apple, so macOS only asks once whether you want to open an app downloaded from the internet. Click **Open**.

**Version 0.1.0 only** wasn't notarized, so macOS stops it the first time with a warning that it can't check the app. To get past that once:
   - **macOS 15 or later:** close the warning, open **System Settings → Privacy & Security**, scroll down to the message about Nudgely, and click **Open Anyway**. Then confirm with your password or Touch ID.
   - **macOS 14:** right-click (or Control-click) Nudgely in Applications, choose **Open**, then **Open** again.

Nudgely has no Dock icon. Look for a small calendar page showing today's date in the menu bar, near the clock.

## 2. Let it see your calendars

Click the menu bar icon, choose **Grant access**, and click **Allow** in the macOS dialog. Nudgely only reads and changes your calendars on this Mac. It never sends them anywhere.

If you said no by mistake, turn it on in **System Settings → Privacy & Security → Calendars**.

Reminders are optional. Turn them on in **Settings → Reminders** if you want your Apple Reminders next to your events.

## 3. Add Google, Outlook or Exchange calendars

Nudgely shows whatever calendars macOS has. To add a work or Google calendar:

1. Open **System Settings → Internet Accounts**.
2. Add the account (Google, Microsoft Exchange or Outlook) and sign in.
3. Make sure **Calendars** is switched on for that account.

It appears in Nudgely within a few seconds. Choose which calendars to show in **Settings → Calendars**.

## 4. Everyday use

**The popover** (click the menu bar icon)
- **Next up** at the top shows the next meeting, with a bar showing how much time is left and a **Join** button when there's a video link.
- Below it are today's agenda, the free gaps between meetings, and a month view. Click an event for its details.
- **◐** in the header switches to **Now / Next**, a calmer view that shows only what's happening now and what's next.

**Join meetings**
- Zoom, Google Meet, Teams and Webex links are found automatically, even inside Outlook "Safe Links".
- A small alert floats up 1 minute before a meeting with a video link, with **Join** and **Snooze** buttons. It never takes over your keyboard; click it if you want to use ↩ to join, 1 or 5 to snooze, or Esc to dismiss.
- **⌘⇧J** joins the current or next meeting from any app.

**The command bar** (**⌥Space** from anywhere, or **⌘F** in the popover)

Type, then press **↩**. Use **↑↓** to pick a row, **Tab** to switch between event and reminder, and **Esc** to close.

| Type | What happens |
|---|---|
| `Lunch with Sam tomorrow 12pm @Cafe` | Creates an event (with a location) |
| `Standup every weekday 9:30am` | Creates a repeating event |
| `Buy milk` (then Tab) | Creates a reminder |
| `budget` | Searches your calendar a year back and ahead |
| `time in Tokyo` | Shows the time in another city |
| `focus 25`, `just 5`, `focus until standup` | Starts a focus session |
| `join`, `copy agenda`, `copy availability` | Runs an action |

**Edit and delete**
- Open an event and press **✎** (or **⌘E**) to change it. For a repeating event, you choose this one or all future ones.
- To delete, right-click an event and choose **Delete…**.

**Share when you're free**
- The availability button in the header lists your free slots, inside your working hours. Copy them into an email or chat.
- Set your working hours in **Settings → Availability**.

## 5. Focus & Flow

These are gentle tools for staying on track between meetings. Everything is in **Settings → Focus & Flow**.

- **Focus sessions** (25 minutes by default) always end a few minutes before your next meeting, so you're never late. When time's up, choose **Keep going +10**, a **5 min break**, or **Stop**.
- **Wrap-up nudge:** a quiet note 5 minutes before a meeting so you can finish what you're doing.
- **Travel time:** for in-person meetings, open the event and add travel time. You then get "leave in 5 min" and "time to leave" nudges.
- **Time disc:** switch the menu bar icon to a disc that empties as your next meeting gets closer.
- **Full-screen alert:** turn this on if a small alert is too easy to miss. It covers the screen when a meeting starts.
- **Do Not Disturb:** apps can't turn on a Focus mode directly. Make a Shortcut that does it, and type its exact name in Settings. Nudgely runs it when focus starts and ends.

## 6. Settings

Open them with the gear in the popover, or press **⌘,** while the popover is open. Use the search box at the top left to find any setting.

| Page | What's there |
|---|---|
| General | Menu bar format, the date icon or time disc, 12/24-hour time, the first day of the week, opening at login |
| Calendars | Which calendars show, where new events go, and whether declined events show |
| Meeting Alerts | When alerts appear, sound, extra video services, calendars to skip |
| Focus & Flow | Focus length, nudges, travel time, full-screen alert, Now / Next |
| Availability | Working hours and days, the shortest slot, a second time zone |
| Reminders | Show Apple Reminders |
| Keyboard Shortcuts | Change ⌥Space and ⌘⇧J if they clash with another app |

## 7. What it can't do

These are macOS limits for calendar apps other than Apple's own:

- You can't invite people or accept or decline invites from Nudgely. Event details have an **Open in Calendar** button for that.
- Alerts and nudges only appear while your Mac is awake and Nudgely is running. Turn on **Open Nudgely when you log in** in Settings → General.
- It's Mac-only. There's no iPhone version.

## 8. If something's wrong

| Problem | Try this |
|---|---|
| No events show | Check Privacy & Security → Calendars is on for Nudgely, and the calendars are switched on in Settings → Calendars |
| A Google or work calendar is missing | Check that it's added in Internet Accounts with Calendars on |
| ⌥Space does nothing | Another app may use it. Pick a new key in Settings → Keyboard Shortcuts |
| No Join button | The link may be from a service Nudgely doesn't know. Add its domain in Settings → Meeting Alerts |
| No alert appeared | Alerts only show for meetings with a video link, unless you turn off "Only meetings with a video link" |

**Reporting a bug:** send the person who shared Nudgely with you a screenshot, what you did, and what you expected. Include the version from **Settings → About Nudgely**.

To remove Nudgely, quit it from the popover footer and move it from Applications to the Trash. Your calendars aren't affected.
