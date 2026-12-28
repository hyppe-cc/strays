---
name: strays-design
description: The design system of the Strays Mac app - text sizes, grounds, corners, highlights, icons, menus and motion. Use before adding or changing anything people see in Strays (a view in ui/, a native control in bridge/, a menu, a tooltip, a bar, a dialog), when something looks out of date or does not match the rest, or when asked to restyle, polish or review the look of the app.
---

# How Strays looks

The menus are the model: near-black, or near-white in a light space, few sizes, medium and semibold text, a real icon in every row, one highlight.
When unsure how something should look, open `bridge/strays_menu.m` and do what it does.

Values live in one place, `ui/style.blood`. **Use its names; never write a size, a colour or a radius in a view.**
If nothing there fits, first try the nearest one. Only then add a name, with a comment that says what it is for.

## Text

| Name | What | For |
|---|---|---|
| `TITLE` | 15 semibold | The name of a page, or of the file in the viewer |
| `STRONG` | 13 semibold | What is pressed (buttons), and where people are (the row that is on) |
| `BODY` | 13 medium | Everything read first: names, rows, messages |
| `NOTE` | 12 medium | What explains or measures it: details, reasons, tooltips |
| `TINY` | 11 medium | Under a name, over a column, under an icon |
| `UNSEEN` | 0 | A button that shows only what lies over it; its name is for VoiceOver |

- Nothing lighter than medium: regular looks thin on near-black. No half points.
- Importance comes from weight and from `k.ink` or `k.dim`, not from one more size.
- On the shell use `s.ink()`, never `k.ink`: a light theme needs dark words.
- Measure with the same font that draws, and cut with `fit_name`, which keeps the extension.

## Grounds

| Name | For |
|---|---|
| `k.ground` | Under the files, the viewer and the menus, and whatever floats |
| `k.card` | What lies on it: tiles, folders, bars, capsules |
| `k.rim` | 1 point around what floats |
| `k.ink`, `k.dim`, `k.red` | Words, what explains them, and what takes something away |

- `k: Tone` comes from `s.tone()` once, in `draw`, and is handed down. It is dark, or light when the theme of the space is.
  **Everything has to work in both**: white is only for what lies on `BLUE` or over a picture.
- In native code ask `strays_shell_light()`. The window has the matching appearance, so controls and popovers follow by themselves; for a grey of our own use `by_look`.

- What floats (tooltips, messages) has `bare_style(v, k, round)` and `float_plate` on it when its size is known, else `float_style`. No grey boxes, and no shadow in the canvas unless it is in the hand.
- The sidebar has no ground of its own: the material of macOS and the theme show through it.

## What lights up

- On a known ground: `rgb(k.lit(k.ground))` or `rgb(k.lit(k.card))`. It takes the tone of the space, as the menus do. Pressed is the same with `part` 1.6.
- On the shell, whose colour nobody knows: `ground(ink, ON)`, `OVER` under the pointer, `DOWN` when pressed.
- **The trap:** the canvas mixes transparent colours in linear light and macOS does not. White at 10 % in the canvas looks two or three times
  brighter than in a native view. So never copy an alpha from one to the other, and on a known ground use a solid colour from `k.mix(under, t)` or `blend(a, b, t)`.
  Dark words on light also fade sooner than white on dark: a greyed thing needs about 0.7 there, not 0.5.
- `BLUE` is for what is picked and for the one main button. `k.red` takes something away. `GREEN` is live. Only folders have colours of their own, which say what they hold.

## Shape and room

- What lies on the shell gets its ground from `plate` in `ui/plate.blood`, never from a `bg` with round corners: the canvas and macOS mix half-clear
  pixels differently, and a pale edge over the shell comes out as a white sliver. A plate has the shadow, the rim and the exact curve of a Mac window.
- An emoji on the shell is drawn with `s.draw_face`, never as text and never with an opacity, for the same reason.
- Corners: `ROUND_SHELL` 16 for the panels, the viewer and the floating sidebar, the same as a Mac window, `ROUND` 12 for what floats, `ROUND_CARD` 10, `ROUND_ROW` 8, `ROUND_PART` 6 for what lies in a row.
  What is inside is less round than what is around it. Buttons with one icon over a picture are circles.
- Rows: 28 points in a menu and in the tree of a project, 32 in the sidebar, 38 in the menu of the `+`, 44 in the list with pictures.
- Icons have a fixed column of 22 points, 8 before the text, so all names start on one line. 15 to 16 points, medium weight, one tone.
  An emoji can take that place at the same size. If one row of a group has an icon, all of them do.
- What is being typed over in its row uses `typing_style` and `typing_field`: a blue line around the row, the text selected, a check at the right.
  Names are never asked for in a dialog when the thing has a row of its own.
- Dimmed means hidden or made by tools: `k.dim` for the name and the icon at 0.5. It can still be used, unlike what is greyed.
- What lies tilted, or has a shape of its own, like the folders, is a picture from the bridge (`strays_paint`). Its words are drawn by the canvas over it.
- Folders have four colours, `FoldHue` in `ui/style.blood` with the ink for each; the paint is in `strays_folder.m`. A new one needs both, and 4.5 to 1.
- Room comes before lines. A line only separates groups, never rows.

## Menus

- Always our own: `item(mut m, text, msg, icon, keys)` in `ui/menus.blood`, opened with `choose` in `main.blood`. In native code, `strays_menu_open`.
  An `NSMenu` stops the app while it is open, and then nothing moves after it closes.
- From a button, give its rectangle, and the menu points at it. From a right-click, give the point.
- Each choice has an icon, and its keys if it has any. One that cannot be used is greyed, not missing. `…` means a question follows.
- Red is not used in menus: what deletes for good asks first.

## Movement

- Times are in `docs/DESIGN.md`, under Movement; springs in `ui/motion.blood`. No bounce, nothing over 0.3 s, and nobody waits for it.
- Going to another place slides the way the places lie. What changes size opens, and its neighbours glide to make room: nothing jumps.
- What opens from a thing grows out of it and goes back into it, as a picture does from its tile. A native view on a moving panel moves in the same frame.
- With Reduce Motion only fades stay.

## Native controls

- The bar above the files is AppKit. Give it `strays_font(YES)` for what is pressed and `strays_font(NO)` for the rest, and grey instead of the accent
  for what is on, a dark one in a light space: white there does not show. Under each button lies a `StraysBarPlate`, a hairline and a trace of shadow.
- A control made empty and filled later gets its height only then: on macOS 27 it is 0 before, and no press finds it.
- A popover with something to type in calls `strays_popover_keys`, or the canvas takes its keys.
- The live panel and the popovers (emoji, themes) follow the material of macOS on purpose, see D-71, D-80 and D-84. Their sizes of text are the same as here.
- The welcome has a look of its own.

## Words

Plain words in sentence case, except the names of commands in menus. Buttons say what they do. English and Spanish both, in `ui/strings.blood`,
and Spanish is longer: check that it fits.

## Before it is done

1. `grep -nE 'Font\.sized|radius: [0-9]|0x[0-9a-f]{6}' ui/view_*.blood ui/row.blood` finds nothing new.
2. It reads with no theme, with a dark one and with a light one.
3. Names too long for their place are cut, and still say what they are.
4. A click lands where the thing is drawn: positions are in `ui/grid.blood` and `ui/row.blood`, with tests.
5. `blood check` and `blood test` pass, and `docs/DESIGN.md` says the same as the app.
