# PhotoEditingEffects

Batch photo themes for [PhotoCraft](https://github.com/storytold/photocraft), the free, open-source photo editor. Drop a folder of photos onto a theme and get edited copies. Your originals are never changed.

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

## Requirements

- Windows with PowerShell 5.1 or later
- PhotoCraft (made with version 0.24.6), installed in the default folder:
  `C:\Program Files\ArtCraft\PhotoCraft`

If PhotoCraft is installed somewhere else, change the `$cli` path near the top of the theme's `.ps1` file.

## How to use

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

Edited copies are saved as JPG in a new folder inside your photo folder, named after the theme (`Golden Wedding` for the Wedding theme).

Themes with a `look.json` can be adjusted by editing the values in that file.

### Options

| Option | What it does |
|---|---|
| `-Out "D:\Edited"` | Saves to a different folder |
| `-AtOnce 4` | Number of photos edited at the same time (default 3) |

JPG, PNG and TIFF files are supported. Subfolders are not included. Photos already in the output folder are skipped, so you can stop and restart a batch. To redo a photo, delete its edited copy first.

## Known limits

- **Wedding:** photos without a clear face are skipped. In group photos, a sleeve or small area can sometimes be missed.
- **Landscape:** detail in pure white, overexposed areas cannot be recovered. Strong sharpening can leave a thin dark edge between bright mountains and the sky.
