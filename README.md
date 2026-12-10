<img src="docs/icon.png" width="96" alt="CustomBar icon">

# CustomBar for MacBooks

Your name and titles, scrolling across the MacBook Pro Touch Bar like a news ticker.
Pulled along by a rocket, a race car, a capybara or a family of kittens.

![All eight themes](docs/themes.png)

- **Eight themes:** Classic, Space, Race car, Capybara, Ocean, Hacker, Cat and Snow
- **Switch themes on the Touch Bar:** tap the theme button and pick one
- **Your own Exit button:** change its text, icon and side, or make it icon-only
- **Your own text:** up to three lines, each with one of 24 icons
- **Live date, time and battery level**
- **Colour or plain white**, effects on or off, and any speed you like
- **Tap the ticker** for a burst of speed and sparks

![Picking a theme on the Touch Bar](docs/picker.png)

## What you need

- A MacBook Pro with a Touch Bar
- macOS 13 or later
- Apple's free Command Line Tools. If you don't have them, run `xcode-select --install` and finish the installer first.

## Install

Open Terminal and run:

```bash
git clone https://github.com/daniyalimam5/custombar.git
cd custombar
./install.sh
```

The app is built on your own Mac and put in `~/Applications`. It doesn't ask for your password.

![The CustomBar window](docs/settings.png)

The bar at the top of the window is a live preview. Changes are saved as you make them and show up on your
Touch Bar straight away.

## Use

| To do this | Do this |
| --- | --- |
| Go back to the normal Touch Bar | Tap **Exit** |
| Bring the ticker back | Tap the person button on the right of the Touch Bar |
| Switch themes | Tap the theme button next to **Exit**, then pick one |
| Change your text, buttons or speed | Click the menu bar icon, then **Settings…** |
| Open it whenever you log in | Tick **Start at login** in the window |
| Stop it completely | Click the menu bar icon, then **Quit** |

The constant motion uses some battery. Tap **Exit** to pause it.

Emoji show up as plain shapes, so use the built-in icons instead.

## Update or remove

```bash
git pull && ./install.sh
```

```bash
./uninstall.sh
```

## Privacy

The app never goes online and needs no special permissions. Your text stays in the app's preferences on your Mac.

## Good to know

Apple has no public way to keep something on the Touch Bar all the time, so this app uses undocumented macOS
functions. They work on macOS 27, but a future update could break them. It has been tested on a 13-inch M1 MacBook Pro.

To add a theme of your own, start with [Sources/Theme.swift](Sources/Theme.swift).

To control it from a script or Shortcuts, post `custombar.show`, `custombar.hide`, `custombar.themes` or `custombar.boost`:

```bash
osascript -l JavaScript -e '$.NSDistributedNotificationCenter.defaultCenter.postNotificationNameObject("custombar.show", $())'
```

---

Made by [Daniyal Imam](https://www.linkedin.com/in/daniyalimam/)
