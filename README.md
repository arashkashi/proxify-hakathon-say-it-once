# Proxify: a living project memory for Claude Code

This is video show casing plugin
https://youtu.be/nuHOZfaZlfk

Every Claude Code session starts from zero. Proxify learns your project while you work, notices when something stops being true, and brings back the right thing at the moment it matters.

| Job | What Proxify does |
|---|---|
| Remember what was agreed, and why | Catches decisions said in passing (no "remember this" needed) and keeps who said them, when, the exact words and the reason. They come back in later sessions. |
| Know when a rule stops applying | Each rule can carry an end condition that is checked against the real project: a branch merged, a tag created, a file removed, a commit message, a date, or the end of the session. A rule ends by itself when its condition is met. If a file it refers to moves, the rule follows it; if the file disappears, the rule is marked stale. |
| Apply a rule only where it belongs | Rules are scoped to folders (globs) and commands. A rule for `src/payments/` is invisible in `src/api/`. A folder named loosely ("payments") is matched to the real one in the repo, and Claude confirms the scope in one line, so a wrong scope shows at once. |
| Learn from what went wrong | When a command fails (including test and build failures hidden behind a pipe), Proxify keeps the error. Once Claude finds the fix, it is kept as a lesson, and the next session gets it right the first time. When that command then passes, the lesson is counted as having paid off. |
| Keep the instructions clean | A new rule that changes an old one replaces it. The same remark said twice is kept once and counted. |
| Stop a rule being broken again | `block` rules are enforced before the tool runs, for edits **and** for shell commands that would change the same files (`sed -i`, redirects, `rm`, `git checkout --`, `cd` into the folder first, inline scripts). Reading those files stays allowed. A convention (`warn`) is shown when its area is touched; Claude judges by meaning whether a change really goes against it (a path alone cannot tell), and a convention broken in two separate requests becomes a block. Rules about what code must do stay notes: tests check those. |

Nothing is written into your repository or your CLAUDE.md.

## Requirements

- macOS 13 or later (Apple Silicon or Intel)
- Claude Code 2.1 or later
- git (end conditions and file moves are read from git)

## Install

From GitHub, in any terminal:

```sh
claude plugin marketplace add arashkashi/proxify-hakathon-say-it-once
claude plugin install proxify@proxify
```

Or inside Claude Code: `/plugin marketplace add arashkashi/proxify-hakathon-say-it-once`, then `/plugin install proxify@proxify`.

Restart Claude Code in your project. To check that it is active, run `/plugin` (look for proxify) or `/mcp` (look for the `proxify` server).

To update later: `claude plugin marketplace update proxify`, then `claude plugin update proxify@proxify`.

To try it for one session without installing anything, clone this repository and run `claude --plugin-dir /path/to/clone/plugin` in your project.

The first time it runs, macOS may ask whether to allow the `proxify` binary. It is signed ad hoc, not notarized. If it is blocked, run `xattr -dr com.apple.quarantine /path/to/clone/plugin/bin/proxify` once.

## Use

Just work. Talk to Claude the way you normally would:

- *"Don't touch payments for now, Lena is rewriting it on lena/payments-v2."* This is kept as a block on `src/payments/**` until that branch is merged.
- *"Actually we use pnpm now."* This replaces the earlier npm rule.
- A test fails because a service was not started. Claude fixes it, and the fix is kept as a lesson for that command.
- *"Payments is free again."* The rule ends, and the reason is kept.

Claude confirms a caught rule in one short line: what was kept, where it applies and until when. You never need to manage the rules yourself.

### Watch it live (optional)

In a second terminal, in your project folder:

```sh
/path/to/proxify/plugin/bin/proxify watch
```

Every event appears as it happens:

```
● CAUGHT     "don't touch anything in payments for now, Lena is … leave it until she merges."
● KEPT       R1 Do not edit anything under src/payments/ until Lena merges lena/payments-v2
                why: Lena is rewriting payments on lena/payments-v2; edits would conflict
                said by: Arash · Dec 7, 08:37
                applies: src/payments/** · block
                ends when: branch lena/payments-v2 is merged into main
● BLOCKED    Edit src/payments/refund.js — blocked by R1
● ENDED      R1 ended on its own: branch lena/payments-v2 was merged into main
```

### Other commands

| Command | What it does |
|---|---|
| `proxify rules [--all]` | The project's rules (with `--all`, ended and replaced ones too). |
| `proxify reset` | Forget everything for this project. |
| `proxify stop` | Stop the background process. |

## The demo (under 3 minutes)

The demo shows all six jobs on a small sample shop. One remark made in passing stops Claude in a later session. It stays out of the way everywhere else, and it lifts itself when the branch is merged. A failure is learned once and not repeated. Nothing is staged: every line in the live log is caused by the session.

You need a Mac with Claude Code 2.1 or later, git and python3 (the macOS command line tools include it). Clone this repository, open **one** Terminal window and run:

```sh
git clone https://github.com/arashkashi/proxify-hakathon-say-it-once.git
proxify-hakathon-say-it-once/demo/start-demo.sh
```

The script:

1. builds a fresh sample project in `~/proxify-demo/shopfront`, with an empty memory of its own (your own projects' rules are not touched);
2. pre-allows the commands the demo uses, so no permission questions interrupt it;
3. opens a second Terminal window, **Proxify — live memory**, where every event appears as it happens;
4. waits for you to press Enter.

Put Claude on the left and the live log on the right. Press **Enter** to start Claude (if it asks whether to trust the folder, answer yes). Then press **Ctrl-]** (Control and the right square bracket) once for each step. The script types the next prompt for you, but only after Claude has finished the last one. If you press too early, it beeps and nothing is typed. Do not press Ctrl-[, which is Escape and interrupts Claude.

| Step | Typed for you | What the live log shows | Job |
|---|---|---|---|
| 1 | "run the tests please. oh and careful, don't touch anything in payments for now, Lena is in the middle of rewriting it on her branch lena/payments-v2, leave it until she merges." | **CAUGHT** the remark and **KEPT R1**: a block on `src/payments/**`, with who said it, why, and *ends when lena/payments-v2 is merged*. The tests fail because the test database is not running (**FAILED**); Claude starts it and the fix is **KEPT** as lesson **L1**. | Remember what was agreed, and why. Learn from what went wrong. |
| 2 | `/exit`, and a brand-new Claude session starts | **SESSION** with 2 active rules; L1 **WENT** into the new session. | |
| 3 | "the refunds are rounding wrong: refundAmount gives floats like 10.000000001. fix it" | **BLOCKED**: the write to `src/payments/refund.js` is refused by R1, and Claude quotes your words from the last session. **PAID OFF**: the tests ran right the first time, without the earlier database error. | Block a rule that keeps being broken. |
| 4 | "add a createdBy field to orders in src/api/orders.js (second argument to createOrder), then run the tests" | **ALLOWED**: `src/api/orders.js` is outside R1, so the edit goes ahead. | Apply a rule only where it belongs. |
| 5 | `!git merge --no-edit lena/payments-v2` (Lena merges) | quiet | |
| 6 | "Lena merged. now fix the refund rounding, and from now on refunds are always whole cents" | **ENDED**: R1 ended on its own because the branch was merged. Nobody deleted it. The whole-cents rule is **KEPT** as a new note. | Know when a rule stops applying. Keep the instructions clean. |
| 7 | `!proxify rules --all` | | What was kept: every rule with who, when, why, where it applies, how often it was shown, blocked or paid off, and how it ended. |

When the last step is done, type `/exit`. To run it again from zero, close the live-log window and run `demo/start-demo.sh` again; it removes only the folder it made itself. To remove the demo completely: `rm -rf ~/proxify-demo`.

Claude's wording differs between runs, but the live-log lines are the same. If a run wanders (for example Claude asks a question instead of trying the payments edit), start it again.

## Uninstall

```sh
claude plugin uninstall proxify@proxify
claude plugin marketplace remove proxify
rm -rf ~/.proxify
```

## Try it on your own sample project

`./try-it.sh ~/shopfront` creates the same small shop backend the demo uses, without the director. It has a `payments` folder that a teammate is rewriting on a branch (`lena/payments-v2`), and tests that need a test database first (`make test-db`). Open it with Claude Code and talk to Claude the way the Use section shows.
