# Icône

`app-icon.svg` est la source de l'icône. Pour régénérer l'image utilisée par Xcode (1024 × 1024, sans transparence) :

```sh
rsvg-convert -w 1024 -h 1024 app-icon.svg | magick - -background "#14532D" -alpha remove -alpha off ../ChcuScore/Assets.xcassets/AppIcon.appiconset/AppIcon.png
```

(`brew install librsvg imagemagick` si besoin.)
