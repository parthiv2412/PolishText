# Contributing to Polished

Thank you for helping. You don't need to write code: a clear report of a bad suggestion is just as useful.

## Report a problem

[Open an issue](https://github.com/parthiv2412/PolishText/issues) and include:

- **For a bad suggestion:** the sentence you wrote, what Polished suggested and what you expected.
- **For an app that doesn't work:** the app's name, whether the badge appeared, and what <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>P</kbd> did.
- Your macOS version.

Issues are public, so replace any private names or details in your examples first.

## Change the code

1. Fork the repository and create a branch.
2. Make your change.
3. Run the checks and build the app:

   ```bash
   ./scripts/test.sh
   ./scripts/build.sh
   ```

4. Try the app, then open a pull request that says what changed and how you tested it.

## Good to know

- **Prompt examples can leak.** The model sometimes copies names and phrases from the examples in `Engine.swift` into
  people's text. Never put names in them, and test each change on many different sentences with `--check`.
- **Keep the safety checks.** Text is replaced only after Polished has confirmed that the selected text is still the
  original. Please don't weaken that, the password field check or the list of blocked apps.
- **Nothing goes online.** Please don't add analytics or send text to a server.
- **`@State` doesn't compile** with only the Command Line Tools. Use `@StateObject` instead.
- **Changed the design?** Run `./scripts/images.sh` to redraw the app icon and the images in `docs/images`.
