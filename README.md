# Games

One native iPhone app (iOS 16 or later) for the five games on my Home Assistant: Tumble Tower, Tanglewords, Hue Knew, Noughts and Crosses, and Checkers. People using the app and people using the web links play at the same tables.

- `Core/` has the rules, bots and online play. It has no screens in it, so it also builds on Linux.
- `App/` has the screens, in SwiftUI and SceneKit.
- `Checks/` compares the rules with the web games and plays against them. `swift run -c release Checks`

Every push to `main` builds an unsigned `Games.ipa` and puts it under Releases. Sign it with your own certificate to install it.
