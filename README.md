# TokenBoard — floating token/account tracker

A tiny always-on-top widget for Windows 10/11 that tracks **which account + model already used up its tokens for each day of the week**.

No installers, no frameworks, **no downloads** — it runs on the Edge browser that already ships with Windows and a ~60 KB HTML file.

---

## Quick start

1. Double-click **`TokenBoard.vbs`** (silent) or **`TokenBoard.bat`**.
2. The board opens in the top-right corner of the screen, **pinned above every other window**.
3. Make a desktop / taskbar shortcut to `TokenBoard.vbs` so it is one click away
   (right-click the file → *Send to* → *Desktop (create shortcut)*).

A sample account `tco@gmail.com` with `deepseek` + `chatgpt` is created the first time so you can see how it works — delete it with the `✕` on the card.

## How to use it

| Action | How |
| --- | --- |
| Add an account | Type in **Add account — e.g. tco@gmail.com** and press `Enter` |
| Add a model to an account | Type in that account's **Add model (deepseek, chatgpt…)** field and press `Enter` |
| Mark "tokens used up" | Click the checkbox on the day (M T W T F S S) for that model |
| Undo it | Click the same checkbox again |
| Fill a whole model week | Click the small **W** button at the end of the model row |
| Fill a whole day for every model in an account | Click the **day letter** above the checkboxes |
| Mark an entire account used | **✓ all** on the account card |
| Clear one account's week | **⟲** on the account card |
| Previous / next week | `‹` / `›` next to the **W50** pill (or `Alt+←` / `Alt+→`) |
| Jump back to this week | Click the **W50** pill (it lights up when you are on another week) |
| Remove a model | Hover the model row → small `✕` next to its name |
| Delete an account | `✕` on the account card |
| Balance backup | **Export** downloads a JSON file, **Import** restores it |
| Clear the shown week | **Clear week** in the footer |
| Light / dark theme | Click the **sun / moon** button in the top-right corner |

- Every week is stored separately, so when a new week starts all checkboxes are fresh automatically —
  and you can look back at previous weeks with `‹`.
- Today's column is outlined in cyan, and the stats bar shows how many of the week's slots are used.
- A card turns green with a **DONE** badge when every model is used up for the shown week.

## Theme

- The **sun / moon** button switches between the dark glass theme and a light theme.
- The choice is saved with your data, so the board reopens in the same theme (it follows your
  Windows light/dark preference the very first time).
- The theme is applied before the page paints, so there is no flash when opening the window.

## Persistence — what is remembered

| What | Where |
| --- | --- |
| Accounts, models, every day checkbox, shown week | `%LOCALAPPDATA%\TokenBoard\profile` (localStorage) |
| Light/dark choice | same store as the data |
| Window size **and** position (after you drag/resize it) | `%LOCALAPPDATA%\TokenBoard\window.json` |
| Always-on-top on/off | `%LOCALAPPDATA%\TokenBoard\pinned.txt` |

Close and reopen the board and everything comes back exactly as you left it — same theme,
same week, same checked boxes, same window size and place on screen.


## The floating window

- It is created as an **Edge app window** (no tabs, no address bar) with its own private profile,
  and pinned with the Win32 `HWND_TOPMOST` flag, so it stays above other windows.
- Drag it by the title bar; size and position are remembered for the next launch.
- The background watcher re-applies the pin every 2 seconds (some apps try to steal the top spot).
- Close it with the window's normal `✕` — the watcher exits by itself.

Command line options (all optional):

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File TokenBoard.ps1              :: open + pin (default)
powershell -NoProfile -ExecutionPolicy Bypass -File TokenBoard.ps1 -Width 430 -Height 720
powershell -NoProfile -ExecutionPolicy Bypass -File TokenBoard.ps1 -NoTopmost  :: open as a normal window
powershell -NoProfile -ExecutionPolicy Bypass -File TokenBoard.ps1 -Untopmost  :: unpin the running board
powershell -NoProfile -ExecutionPolicy Bypass -File TokenBoard.ps1 -Close      :: close the running board
```

Start it with Windows: press `Win+R`, type `shell:startup`, and put a shortcut to `TokenBoard.vbs` in that folder.

## Files

| File | Purpose |
| --- | --- |
| `index.html` | The whole app UI + logic (vanilla HTML/CSS/JS, offline) |
| `TokenBoard.ps1` | Launches the app window and keeps it always-on-top |
| `TokenBoard.vbs` | Silent launcher (recommended) |
| `TokenBoard.bat` | Same launcher, useful when debugging |
| `README.md` | This file |

## Where the data lives

Use **Export** regularly if the data matters to you; **Import** restores a backup on any machine.
Nothing is sent anywhere; the page works fully offline.

## Notes / troubleshooting

- Requires Windows 10/11 with Microsoft Edge (default on Windows 10) and Windows PowerShell 5.1 (built in).
- If double-clicking `.vbs` does nothing, run `TokenBoard.bat` once to see the error message,
  or run the PowerShell command shown above.
- Antivirus may ask about `.vbs` launchers — the file only starts PowerShell with the local script.
- If the board is not on top after a fullscreen game or a UAC prompt, it re-pins itself within ~2 seconds.
- Resize the window below ~320 px wide and the grid will clip; keep it at 400 px or wider for comfort.
