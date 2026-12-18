# TellMac's brand

Chosen by the user on 13 December 2026 ([DECISIONS.md](../../DECISIONS.md) D-020).

<p align="center"><img src="icon-256.png" width="128" alt="TellMac's icon: a white and an orange quote mark on black"></p>

## The mark

Two curved quote marks: **what you say**. The pill shows the words it heard in quotes ("Open Safari"), and the second mark is lit orange, as the pill is when it hears you.

## Colours

| Name | Hex | Used for |
|---|---|---|
| **Black** | `#000000` | the icon, the pill (the same black, so the pill blends into the notch) |
| **Graphite** | `#1C1C1F` | windows, such as setup |
| **White** | `#F5F5F7` | the first quote mark, text on dark |
| **Signal** | `#FF9F0A` | the one accent: the second quote mark, buttons, progress, the current step. It is also the pill's listening colour |

- **Text on Signal is black**, not white: it reads better.
- **Colours that carry a meaning stay as they are:** green for allowed and done, and the pill's state colours (DECISIONS D-017).

## Rules

- **Use the mark as drawn.** Don't stretch it, redraw it, outline it, or add gradients or shadows. The only shadow is the icon's own, which macOS expects.
- **The orange is always the second mark.** On light backgrounds, the first mark is black (`mark-light.svg`); on dark ones, white (`mark-dark.svg`).
- **One colour only where colour isn't possible:** the menu-bar icon is a template, black on transparent, and macOS tints it.
- **Space around it:** at least one ball's width on every side.
- **Smallest sizes:** the icon at 16 px, and the mark alone at 12 px tall.
- **The name is TellMac:** one word, with a capital T and M.
  - In text, it's set in the system font.
  - There's no lettered logo yet. A picture of the name needs an open-licence font, because Apple's SF Pro licence covers only mock-ups of app screens.
- **Pictures for the README and docs:** a light-grey backdrop (`#F2F2F4` to `#E4E4E9`), with no personal data on screen.

## Files

| File | What it is |
|---|---|
| `icon.svg` | The app icon, 1024 × 1024 points: the shape fills 100…924, with its shadow. |
| `AppIcon.icns` | Every size macOS asks for (16 to 1024 px), for TellMac.app. |
| `icon-1024.png`, `icon-256.png` | The icon as pictures, for pages, the store listing and social previews. |
| `icon-inline.svg`, `icon-inline-128.png` | The icon cropped tight, without margin or shadow, to stand beside text: the README heading uses it at 44 px, aligned top. |
| `layers/background.svg`, `layers/foreground.svg` | The icon as layers, full-bleed, for Apple's Icon Composer (macOS 26's icon style). Not yet made into a `.icon` file. |
| `mark-dark.svg`, `mark-light.svg` | The mark alone, for dark and light backgrounds. |
| `menubar-template.svg`, `MenuBarIconTemplate.png`, `@2x` | The menu-bar icon, 18 × 18 points. |
| `make_svgs.py`, `make-icons.sh` | How all of the above are made. |
| `../../site/assets/` | Copies of `icon-inline.svg`, `icon-256.png` and `icon-1024.png` for the website (D-026). Copy them again if the icon changes. |
| `social-card.html`, `make-social-card.sh` | Make `site/assets/og.png`, the website's link-preview picture (1200 × 630): its own Mac screen with the pill listening, cropped to the middle 720 × 378 points. |

## How it's made

- **One set of measurements** in `make_svgs.py` draws everything.
  - Each quote mark is a ball (radius 102 in the 1024 canvas) with a tail: an outer arc 2.1 times the ball's radius down to the tip, and an inner arc 1.5 times the radius back to the ball.
  - The pair is centred by its outline.
  - The icon's shape is a superellipse (n = 5), close to Apple's continuous-corner shape.
- **In the app,** `Sources/TellMacCore/SetupViews.swift` (`Brand`, `QuoteMark`, `TellMacIcon`) draws the same marks from cubic Béziers printed by `make_svgs.py --swift`. Checked against the arcs on a 1024 × 1024 render: 0 pixels differ.

```sh
python3 docs/brand/make_svgs.py     # the SVGs
sh docs/brand/make-icons.sh         # PNGs and AppIcon.icns; needs rsvg-convert (Homebrew librsvg) and macOS's iconutil
```

## Not done yet

- A lettered name (wordmark) in an open-licence font. A download needs the user's OK.
- An Icon Composer `.icon` file built from `layers/`.
- TellMac.app using `AppIcon.icns` and the menu-bar template. That's with the packaging work.
