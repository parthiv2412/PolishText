<p align="center">
  <img src="docs/images/banner.png" alt="Polished: better English in the Mac apps you already use" width="820">
</p>

**Polished is a free, open-source writing assistant for the Mac.** It corrects your spelling and grammar, and rewrites
your sentences in the tone you choose, right where you are typing.

It uses the language model that Apple builds into macOS. Your text never leaves your Mac, it works offline, and there is
no account, API key or subscription.

<p align="center">
  <img src="docs/images/demo.gif" alt="A message with mistakes is typed, a badge appears, and one click replaces the message with a corrected version" width="640">
</p>

## What it does

| You write | Polished suggests |
|---|---|
| hey john, i didnt recieved the file yet can u send it again pls | Hello John, I have not received the file yet. Could you please resend it? |
| me and my wife was in goa last week so i miss your call | My wife and I were in Goa last week, so I missed your call. |
| i am not agree wit u on this matter | I do not agree with you on this matter. |

- **Checks as you write.** Pause for a moment and a small badge shows how many changes it suggests.
- **Works on demand.** Press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>P</kbd> to correct the selected text or the current paragraph.
- **Shows every change.** New words are highlighted and removed words are crossed out. Nothing changes until you accept.
- **Offers nine tones.** From *Formal* to *Casual*, or *Fix only* to keep your own words. See [Tones](#tones).
- **Leaves private apps alone.** Password fields, terminals, code editors and password managers are never read.

<table>
  <tr>
    <td><img src="docs/images/card-light.png" alt="The suggestion card in light mode, with new words highlighted and old words crossed out"></td>
    <td><img src="docs/images/card-dark.png" alt="The same suggestion card in dark mode"></td>
  </tr>
</table>

## Tones

This is one message in every tone. The draft was: *sorry to disturb you but i just wanted to ask if maybe you have time for a call tomorrow*

| Tone | Use it for | Polished suggests |
| --- | --- | --- |
| **Professional** | Clear and polite, for everyday work. | I apologize for the interruption, but I would like to ask if you might have time for a call tomorrow. |
| **Formal** | Official and respectful, for letters and applications. | I would be grateful if you could provide time for a call tomorrow. |
| **Friendly** | Warm and natural, for people you know. | Sorry to bother you, but I just wanted to ask if you might have time for a call tomorrow. |
| **Casual** | Relaxed, for quick chats. | Sorry to bother you, but do you have time for a call tomorrow? |
| **Confident** | Direct and sure, without filler. | Do you have time for a call tomorrow? |
| **Polite** | Tactful, for requests and difficult news. | Could you please confirm if you have time for a call tomorrow? |
| **Concise** | The same message in fewer words. | Do you have time for a call tomorrow? |
| **Simple** | Short, common words that anyone can follow. | Sorry to bother you. Do you have time for a call tomorrow? |
| **Fix only** | Corrects mistakes and keeps your own words. | Sorry to disturb you, but I just wanted to ask if maybe you have time for a call tomorrow. |

Change the tone on the suggestion card, in the menu bar or in **Settings**. Polished remembers your choice.

## What you need

- A Mac with Apple silicon and macOS 26 or later. It has been tested on macOS 27.2 only.
- Apple Intelligence turned on, in **System Settings**.
- Apple's Command Line Tools with Swift 6.4 or later. You don't need the full Xcode app.

## Install

There is no ready-made download yet, so you build the app yourself. Open **Terminal** and follow these steps.

1. Install Apple's Command Line Tools, if you don't have them:

   ```bash
   xcode-select --install
   ```

2. Download the code and build the app:

   ```bash
   git clone https://github.com/parthiv2412/PolishText.git
   cd PolishText
   ./scripts/build.sh
   ```

3. Copy the app to your Applications folder and open it:

   ```bash
   cp -R build/Polished.app /Applications/
   open /Applications/Polished.app
   ```

4. Give it permission. In the Polished window, click **Open Accessibility settings** and switch on **Polished**. macOS
   requires this before any app can read or change text in other apps.

A comma appears in the menu bar when Polished is running.

> **Updating?** macOS treats every new build as a new app. After you replace Polished, remove it from the Accessibility
> list with **–**, then add it again with **+**. Switching it off and on isn't enough. To avoid this, create a code signing
> certificate called `Polished Local Signing` in Keychain Access, and `build.sh` will sign every build with it.

## Use it

1. Type in any app, then pause. The badge <img src="docs/images/badge.png" alt="with a comma and a number" height="24"> appears near your text.
2. Click it to see the suggestion.
3. Press <kbd>Return</kbd> to replace your text, or <kbd>Esc</kbd> to dismiss the suggestion.

If the badge doesn't appear in an app, select your text and press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>P</kbd>. If an app doesn't
allow its text to be replaced, Polished copies the suggestion so that you can paste it.

To stop automatic checking in one app, click the comma in the menu bar while you are using that app and untick
**Check in [app name]**.

<p align="center">
  <img src="docs/images/settings-light.png" alt="The settings window, with the nine tones, automatic checking and open at login" width="440">
</p>

## Privacy

- All corrections run on your Mac with Apple's on-device model. Polished contains no networking code.
- Your text is not saved. Recent suggestions stay in memory until you quit.
- Polished doesn't record keystrokes. It reads the text field you are using, through the macOS Accessibility feature.
- To replace text, it briefly puts the suggestion on the clipboard, pastes it, then puts back what you had copied.

## Limits

- **Read each suggestion before you accept it.** The model is small. It can miss mistakes or shift your meaning. Polished
  rejects suggestions that lose a number or a link, or that add a name, day or number it can tell you didn't write.
- It only corrects English. Other languages are left as they are.
- Replacing text has been tested in TextEdit, Google Chrome and the Claude app. Other apps may behave differently, and
  Google Docs probably won't show the badge.

## How it works

```mermaid
flowchart TD
    A[You pause typing] --> B[Read the current paragraph]
    B --> C[Apple's on-device model suggests an edit]
    C --> D{Is it safe?}
    D -- No --> E[Keep your text]
    D -- Yes --> F[Show the badge and card]
    F -- You accept --> G[Check the text is unchanged, then replace it]
```

| File | What it does |
|---|---|
| [`Engine.swift`](Sources/Polished/Engine.swift) | Talks to the model, and the checks that reject unsafe suggestions |
| [`Style.swift`](Sources/Polished/Style.swift) | The nine tones and their instructions |
| [`TextAccess.swift`](Sources/Polished/TextAccess.swift) | Reads and replaces text in other apps |
| [`Controller.swift`](Sources/Polished/Controller.swift) | Decides when to check, and which apps to skip |
| [`WordDiff.swift`](Sources/Polished/WordDiff.swift) | Works out which words changed |
| [`Panels.swift`](Sources/Polished/Panels.swift) | The badge, the suggestion card and the settings window |
| [`Brand.swift`](Sources/Polished/Brand.swift) | The colors, the comma, the app icon and the highlighter |
| [`main.swift`](Sources/Polished/main.swift) | The menu bar item and the keyboard shortcut |

You can try the corrections from Terminal, without opening the app:

```bash
build/Polished.app/Contents/MacOS/Polished --check "he dont know where is the office"
```

## Contribute

Bug reports, ideas and pull requests are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Polished is released under the [MIT License](LICENSE). You can use, change and share it, as long as you keep the license
notice.

Polished is an independent project. It is not connected to Apple or Google.
