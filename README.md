# Batch-Photo-Presets
Batch Photo Presets: 14 Free Looks for PhotoCraft
Batch photo themes for [PhotoCraft](https://github.com/storytold/photocraft), the free, open-source photo editor. Drop a folder of photos onto a theme and get edited copies. Your originals are never changed.

![The photo editor with three mountain photos selected and the Golden Hour theme applied](images/editor.png)

## Before and after

![Original photos next to the Landscape, Golden Hour and Fine Art Black & White themes](images/before-after.jpg)

## Themes

| Theme | Look |
|---|---|
| **Wedding Theme** | Natural skin and clothing colours, with a warm golden-hour background. Finds people automatically by their faces. |
| **Landscape Theme** | Cinematic teal and orange with crisp detail. Measures each photo and adapts highlights, shadows and exposure to it. |
| **Clean Analog Theme** | Soft, slightly muted 35mm film look with fine grain. |
| **Cinematic Theme** | Teal shadows, warm highlights and rich contrast. |
| **Vintage Retro Theme** | Warm, faded colours with grain and a gentle glow. |
| **Dark & Moody Theme** | Deep shadows with muted, earthy colours. |
| **Bright & Airy Theme** | Bright, soft and pastel. |
| **Old Money Luxury Theme** | Cream highlights, warm browns and muted colour. |
| **Fine Art Black & White Theme** | Strong monochrome with deep blacks and fine grain. |
| **Korean Soft Aesthetic Theme** | Bright and soft with light pink and peach tones. |
| **Editorial Fashion Theme** | Crisp, rich magazine-style colour. |
| **Golden Hour Theme** | Warm late-afternoon light with a soft glow. |
| **Japanese Street Film Theme** | Natural greens, cool shadows and film grain. |
| **Minimalist Clean Theme** | A light, natural clean-up without a filter look. |

The same photo in all 14 themes, at full strength:

![One lake and mountain photo shown in the original and all 14 themes](images/themes.jpg)

## Requirements

- Windows with PowerShell 5.1 or later
- PhotoCraft (made with version 0.24.6), installed in the default folder:
  `C:\Program Files\ArtCraft\PhotoCraft`

If PhotoCraft is installed somewhere else, change the `$cli` path near the top of each `.ps1` file you use.

## How to use

### Photo editor

Double-click `OPEN PHOTO EDITOR.cmd`, or drag photos or a folder onto it.

1. Add photos and click the ones you want. Selected photos get an orange border and a tick.
2. Choose a theme and set its strength. A preview appears on the current photo after a moment. The **Preview** button turns this on or off.
3. Click **Apply** to use the theme on every selected photo. Nothing is saved yet.
4. Click **Export** to save them at full size. Export runs the same theme scripts as the command line and never overwrites a file.

Exports go into a folder named after the theme, next to your photos. Use **Choose folder** to save somewhere else, but not in the folder that holds the originals.

### Quick launcher

1. Drag a photo folder, or one or more photos, onto `DRAG PHOTOS HERE.cmd` in the main folder.
2. A numbered preview opens, showing one of your photos in every theme.
3. Type the number of the theme you like, or `N` to preview another photo.
4. Type a strength from 1 to 100. Lower is more subtle.

The edited folder opens when it's done, and you can then try another theme. Or run it as a command:

```powershell
powershell -ExecutionPolicy Bypass -File ".\Photo-Themes.ps1" "D:\MyPhotos"
```

### Use one theme directly

**Drag and drop:** open a theme folder and drag your photo folder onto `DRAG PHOTO FOLDER HERE.cmd`.

**Command line:** run these from the main folder.

```powershell
powershell -ExecutionPolicy Bypass -File ".\Landscape Theme\Apply-Landscape.ps1" -In "D:\MyPhotos"
```

```powershell
powershell -ExecutionPolicy Bypass -File ".\Wedding Theme\Apply-GoldenWedding.ps1" -In "D:\MyPhotos"
```

```powershell
powershell -ExecutionPolicy Bypass -File ".\Cinematic Theme\Apply-Cinematic.ps1" -In "D:\MyPhotos"
```

Every theme works the same way: run the `.ps1` in its folder and give it your photo folder.

Edited copies are saved as JPG in a new folder inside your photo folder, named after the theme (`Golden Wedding` for the Wedding theme). Below full strength, the number is added, such as `Cinematic 60`.

Themes with a `look.json` can be adjusted by editing the values in that file.

### Photo types

- **Pictures:** JPG, PNG, TIFF, WebP, HEIC, BMP, GIF, PSD, EXR, HDR, TGA and more.
- **Camera RAW:** NEF, CR2, ARW, DNG, RAF, RW2, PEF, ORF and others that PhotoCraft can open. Some RAW types, such as compressed ORF, open only as the camera's built-in preview.
- **Canon CR3 and AVIF** depend on Windows' own image extensions from the Microsoft Store.
- **JPEG XL** does not open in PhotoCraft 0.24.6.

Edited copies are always JPG. If `DSC_1.JPG` and `DSC_1.NEF` are in the same folder, the RAW copy is named `DSC_1_NEF.jpg`.

### Options

| Option | What it does |
|---|---|
| `-Out "D:\Edited"` | Saves to a different folder |
| `-Strength 60` | Strength of the look, from 1 to 100 (default 100) |
| `-AtOnce 4` | Number of photos edited at the same time (default 3) |

Subfolders are not included. Photos already in the output folder are skipped, so you can stop and restart a batch. To redo a photo, delete its edited copy first.

## Known limits

- **Wedding:** if no clear face is found, the whole photo gets the golden look, including any people in it. In group photos, a sleeve or small area can sometimes be missed.
- **Landscape:** detail in pure white, overexposed areas cannot be recovered. Strong sharpening can leave a thin dark edge between bright mountains and the sky.

## License

Copyright 2026 Aizaz-hash. Licensed under the [Apache License 2.0](LICENSE).

---

Made with care by [Aizaz-hash](https://github.com/Aizaz-hash). Free and open source. If these themes help you, a star on the repo is appreciated.
