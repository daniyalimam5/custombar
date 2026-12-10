# Touch Bar Ticker

Your name and titles, scrolling across the MacBook Pro Touch Bar like a news ticker.

![The ticker on a Touch Bar](docs/ticker.png)

- Up to three lines of your own text, each with an icon
- Live date, time and battery level
- Animations: a waving name, a light sweep, bouncing bars, drifting stars and a paper plane
- Tap the ticker for a burst of speed and sparks

## What you need

- A MacBook Pro with a Touch Bar
- macOS 13 or later
- Apple's free Command Line Tools. If you don't have them, run `xcode-select --install` and finish the installer first.

## Install

Open Terminal and run:

```bash
git clone https://github.com/daniyalimam5/touchbar-ticker.git
cd touchbar-ticker
./install.sh
```

The app is built on your own Mac and put in `~/Applications`. It doesn't ask for your password.
A settings window opens the first time: type your name and titles, then click **Save**.

![The settings window](docs/settings.png)

## Use

| To do this | Do this |
| --- | --- |
| Go back to the normal Touch Bar | Tap **Exit** |
| Bring the ticker back | Tap the person button on the right of the Touch Bar |
| Change your text, icons or speed | Click the app's menu bar icon, then **Settings…** |
| Open it whenever you log in | Click the menu bar icon, then **Start at Login** |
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

To control it from a script or Shortcuts, post `touchbar-ticker.show`, `touchbar-ticker.hide` or `touchbar-ticker.boost`:

```bash
osascript -l JavaScript -e '$.NSDistributedNotificationCenter.defaultCenter.postNotificationNameObject("touchbar-ticker.show", $())'
```
