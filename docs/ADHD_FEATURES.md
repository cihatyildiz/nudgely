# Making Nudgely helpful for people with ADHD

*Proposal, 18 Dec 2026. **Tier 1 (#1–#4) is built** (spec F14–F17). Tiers 2 and 3 are still ideas.*

Defaults chosen for the open questions (all can be changed in Settings → Focus):
- Focus sessions stay **private** (not written to the calendar).
- Now / Next is a **toggle button** in the popover header.
- Nudges are **silent**.

## Why Nudgely is a good fit

Nudgely already sits where ADHD-friendly tools need to be: in the menu bar, always visible, a glance away, and it knows what's coming next. Most ADHD apps are separate planners you have to remember to open. Nudgely can help *at the moment it matters*, without asking for another habit.

This isn't a medical tool, so the copy should never promise outcomes. Everything ADHD-specific should be **optional and calm by default**.

## The problems we design for

| Challenge | What it looks like in a workday | Nudgely piece that can help |
|---|---|---|
| **Time blindness** | "It's 2:50?! The meeting was at 2:45." 20 minutes feels like 5 | Menu bar countdown, Next up card |
| **Transitions and hyperfocus** | Hard to stop deep work, or to start again after a meeting | Meeting alerts, now line |
| **Getting started** | A big task sits there all day | Reminders, Block time |
| **Working memory** | Forgetting the link, the doc, what the meeting is about | Join button, doc chips |
| **Overwhelm** | A full calendar view causes shutdown | Day health line |
| **Estimating time** | "This will take 10 minutes" (it takes 50) | Free slots, focus blocks |

## What the research and other apps say

- **There's no good evidence for strict 25/5 Pomodoro with ADHD.** The research is mostly on students without ADHD. The common, sensible advice is a *timer as outside structure*, with **flexible lengths**, a **short first session**, and a **wrap-up buffer** so the timer doesn't yank you out of hyperfocus ([publicspace.net](https://www.publicspace.net/focus/pomodoro-adhd/), [Ellie](https://ellieplanner.com/productivity-guides/pomodoro-for-adhd), [DEV summary](https://dev.to/andronaft/does-the-pomodoro-technique-work-with-adhd-what-the-research-says-and-what-to-try-instead-3e2h), [student break study](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12292963/)).
- **Visual time and gentle transitions are what users praise.** Tiimo is known for visual timelines and gentle transition alerts. Llama Life gives every task its own countdown and an estimated finish time ([Saner](https://blog.saner.ai/best-adhd-planners/), [Lifestack](https://lifestack.ai/blog/adhd-time-management-apps), [visual timers](https://elevenapril.com/blog/best-visual-timer-apps-for-adhd)).
- **Our edge:** those apps are separate planners. Nudgely reads your *real work calendar*, so it can do things they can't, such as "you have 38 minutes before Standup: one focus round fits".

These are mostly blog sources of uneven quality. Treat them as reasonable practice, not proven findings.

---

## Feature ideas, ranked

Effort assumes the current codebase: **S** about a day, **M** 2–4 days, **L** about a week+.

### Tier 1: build these first (the "Focus & Flow" release)

#### 1. Flexible focus timer that fits your calendar (M)
This is our take on Pomodoro, the user's own example.
- **Starting a session:**
  - **Start focus** from the command bar ("focus", "focus 25", "focus until standup"), from the Next up card, or from any free slot.
  - **Fits the gap automatically:** "Focus until 10:55, 5 min before Standup". It never runs into a meeting.
  - **Presets:** 10 / 25 / 45 / custom, plus a **"just 5 minutes"** starter for days when starting is hard.
- **During the session:**
  - The menu bar shows a **shrinking ring and the minutes left**.
  - At the end, a calm "Time's up. Keep going 10 more, take a break, or stop?" **No forced breaks.**
- **Breaks:** short break suggestions, such as stand up or get water. They're optional and off by default.
- **Optional extras:**
  - Write the session to the calendar as "Focus", so teammates see you're busy. Reuses Block time.
  - Turn on macOS Focus (Do Not Disturb) through a Shortcut the user picks. This is the only way third-party apps can do it, and it needs one-time setup.

#### 2. Transition nudges ("wrap-up warnings") (S)
- **Staged warnings** before meetings, for example:
  - **15 min:** a quiet menu bar color change
  - **5 min:** a small nudge: "Wrap up: save your work. Standup at 10:00."
  - **1 min:** the existing alert, with Join
- **During a focus session,** the 5-minute nudge says *what to do* ("Write one line about where you stopped") so restarting is easier.
- **"Leave by" warnings** for in-person events, with a travel time chosen per event.
- **Optional full-screen alert** at start time, for people who miss pop-ups. This is also a Dot feature we lack.

#### 3. Visual time everywhere (S–M)
- **Menu bar icon option:** a "time disc" that empties as the next meeting gets closer, like a Time Timer.
- **Next up card:** a bar showing "time left until the next thing", not only a number.
- **Gap labels in today's agenda:** "38 min free" between meetings, with a **Focus** button right there.

#### 4. Now / Next mode: a calm view (S)
- A one-click popover mode showing only three lines:
  - **Now:** the current meeting or focus session
  - **Next:** the next meeting, with its countdown
  - **One thing:** a single reminder you pinned as today's focus
- The month grid and full agenda are hidden and one click away. This is for overwhelm days.

### Tier 2: high value, a bit more work

#### 5. Morning plan, 2 minutes (M)
A gentle first-open-of-the-day screen: "Here's your day: 4 meetings, 3h free."
- **Pick up to 3 things** from your reminders. It refuses a 4th, kindly.
- **Drag each into a free slot,** or press "Fit them in" to place them for you (using Block time logic).

#### 6. End-of-day shutdown (S–M)
- **"What got done":** completed reminders and focus sessions, shown as *wins*.
- **"Move the rest to tomorrow"** in one click. No red "Overdue", no guilt. Open items just roll forward.

#### 7. Estimates that learn (M)
- When starting a focus session for a reminder, ask "How long will this take?"
- **After the session:** "You guessed 20 min, it took 35."
- **Over time:** "Your estimates usually need ×1.6". Focus suggestions and Block time then add that buffer automatically.
- **Private:** stored only on this Mac.

#### 8. Kinder reminders (S)
- **Option to replace red "Overdue"** with a neutral "Still open".
- **Re-surface instead of nag:** an ignored reminder comes back once, at a better time (the next free gap), instead of repeating.
- **Location or time cues** on reminders, using what Apple Reminders already supports.

#### 9. Meeting memory helper (S)
- **10 minutes before a meeting:** a small card with the doc links and the first line of the invite ("What's this about?").
- **Optional:** "jot one note" after the meeting. It's saved locally and shown next time a recurring meeting comes up.

### Tier 3: later, or experiments

10. **Break big tasks into steps (L):** a reminder can have micro-steps, with "show me only the next step". Later, on-device AI could suggest steps (Apple's Foundation Models framework, private).
11. **Body doubling (S):** a "Co-work" action that opens a saved video room or a Focusmate link and starts a focus timer at the same time.
12. **Buffer guard (M):** warns when meetings are booked back-to-back with no transition time, and offers to add a 5–10 min buffer block.
13. **Gentle rewards (S):** a small, tasteful animation and a daily "wins" count. **No streaks that break.** Streaks shame people on bad days.
14. **Day replay (M):** an end-of-day timeline of meetings and focus sessions: "where did my day go?"
15. **Sensory settings (S):** choose alert sounds (or none), alert strength (quiet, normal, strong), and reduce motion. Some of this exists already.

---

## Things to avoid

- **Notification overload.** Every nudge is optional, has a "quiet" level, and *combines with* the others. One nudge at a time, never three.
- **Shame mechanics:** breaking streaks, red overdue piles, "you failed your goal".
- **Rigid rules,** like forced 25/5 or locking the user out.
- **Setup walls.** Start with good defaults and offer the ADHD features in one onboarding question: *"Want extra help with time and transitions?"*
- **Medical claims.** Say "designed with ADHD brains in mind", never "treats" or "cures".

## Recommended next step

Build **Tier 1 (#1–#4)** as a "Focus & Flow" release, about **1.5–2 weeks** with this codebase. Most of it reuses what exists:

| Feature | Reuses |
|---|---|
| Focus timer | Block time, free-slot finder, menu bar icon, alert panel, command bar |
| Transition nudges | Alert scheduler (more lead times plus message text) |
| Visual time | Menu bar icon drawing, Next up card |
| Now / Next mode | Next up card, reminders |

**How to check it helps:** before building much, give a rough version to 3–5 people who say they struggle with time or transitions. Ask only those who volunteer, and don't ask for diagnoses. Ask them after a week:
- Did you miss fewer starts?
- Was anything annoying?
- Which nudge do you keep turned on?

## Open questions for you

1. Should focus sessions **write to the calendar** by default, so others see you're busy, or stay private by default?
2. Do you want **Now / Next mode** as a setting, or as a toggle button in the popover?
3. Is **sound** acceptable at work, or should nudges be visual-only by default?
