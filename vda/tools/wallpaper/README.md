# Wallpaper

`desktop/share/wallpaper.jpg` (2560x1440) is an edit of a photo by Dirk Lach, https://unsplash.com/photos/RYGq_PGtPPk,
used under the [Unsplash License](https://unsplash.com/license) (free to use, including commercially; not an Unsplash+ photo).

Edit: cover-crop to 16:9, 24 px Gaussian blur, darkened to 66%, fine grain. `make-wallpaper.mjs` does exactly that:

    node make-wallpaper.mjs <original.jpg> wallpaper.jpg

It needs `playwright-core` and Google Chrome on the machine that runs it, not in the box. The original is not stored here.
