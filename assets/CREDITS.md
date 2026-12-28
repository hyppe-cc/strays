# Credits

## intro-choir.m4a

- **Title:** Angelic Choir.wav
- **Author:** BuytheField (Freesound user)
- **Source page:** https://freesound.org/people/BuytheField/sounds/434700/
- **Source file used:** Freesound HQ preview, https://cdn.freesound.org/previews/434/434700_4438873-hq.mp3 (MP3, 44.1 kHz stereo, 59.06 s)
- **Licence:** Creative Commons 0 (CC0 1.0 Universal, public domain dedication),
  https://creativecommons.org/publicdomain/zero/1.0/. Checked on the sound's own page on 2026-11-03.
  The page lists "Creative Commons 0" and links to the CC0 deed. Attribution is not required; this credit is a courtesy.
- **Author's description:** "A virtual choir with pad, a soft and sweet sound."

### Processing (ffmpeg)

1. Trimmed to the first 5.5 s, where the choir swells up from silence.
2. Applied a 70 Hz high-pass (2-pole) to remove sub-bass rumble.
3. Faded in over 0.4 s from sample 0 and faded out over 1.2 s (4.3 s to 5.5 s), both quarter-sine curves.
4. Applied a static gain of -4.0 dB to reach -18 LUFS integrated. No dynamic loudness processing or limiting was used.
5. Encoded to AAC-LC at 128 kbps, 44.1 kHz stereo, in an .m4a container with faststart, and stripped the metadata.

Measured result: 5.50 s, -18.0 LUFS integrated, true peak -7.4 dBTP, 0 clipped samples.

## Emoji names and search words

The emoji picker uses data from Unicode: the list of emoji of Unicode Emoji 16.0 and the English and Spanish annotations of CLDR 46.
`tools/emoji.py` made `bridge/strays_emoji_data.h` from them. The pictures of the emoji are those of macOS.

```
UNICODE LICENSE V3

COPYRIGHT AND PERMISSION NOTICE

Copyright © 1991-2026 Unicode, Inc.

NOTICE TO USER: Carefully read the following legal agreement. BY
DOWNLOADING, INSTALLING, COPYING OR OTHERWISE USING DATA FILES, AND/OR
SOFTWARE, YOU UNEQUIVOCALLY ACCEPT, AND AGREE TO BE BOUND BY, ALL OF THE
TERMS AND CONDITIONS OF THIS AGREEMENT. IF YOU DO NOT AGREE, DO NOT
DOWNLOAD, INSTALL, COPY, DISTRIBUTE OR USE THE DATA FILES OR SOFTWARE.

Permission is hereby granted, free of charge, to any person obtaining a
copy of data files and any associated documentation (the "Data Files") or
software and any associated documentation (the "Software") to deal in the
Data Files or Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, and/or sell
copies of the Data Files or Software, and to permit persons to whom the
Data Files or Software are furnished to do so, provided that either (a)
this copyright and permission notice appear with all copies of the Data
Files or Software, or (b) this copyright and permission notice appear in
associated Documentation.

THE DATA FILES AND SOFTWARE ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF
THIRD PARTY RIGHTS.

IN NO EVENT SHALL THE COPYRIGHT HOLDER OR HOLDERS INCLUDED IN THIS NOTICE
BE LIABLE FOR ANY CLAIM, OR ANY SPECIAL INDIRECT OR CONSEQUENTIAL DAMAGES,
OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THE DATA
FILES OR SOFTWARE.

Except as contained in this notice, the name of a copyright holder shall
not be used in advertising or otherwise to promote the sale, use or other
dealings in these Data Files or Software without prior written
authorization of the copyright holder.
```

## Letters of the terminal

`assets/fonts` holds JetBrains Mono 2.304, © 2020 The JetBrains Mono Project Authors, https://github.com/JetBrains/JetBrainsMono,
under the SIL Open Font License 1.1, which is beside the files as `OFL.txt`.

- `JetBrainsMonoNL-Italic.ttf` and `JetBrainsMonoNL-BoldItalic.ttf` are as published by JetBrains.
- `JetBrainsMonoNLNerdFont-Regular.ttf` and `JetBrainsMonoNLNerdFont-Bold.ttf` come from Nerd Fonts 3.5.1, https://github.com/ryanoasis/nerd-fonts,
  which adds icons from: Codicons and Font Awesome (CC BY 4.0), Material Design (Apache 2.0), Weather Icons and Pomicons (OFL 1.1),
  Devicons, Octicons, Seti UI, Font Awesome Extension, Powerline, Powerline Extra, Power Symbols and Hack (MIT), and Font Logos (no licence stated).
