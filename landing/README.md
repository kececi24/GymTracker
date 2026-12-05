# GymTracker landing page

A standalone static landing page adapted from the Recipe Recommendation project's `layout.html` and `home.html`. The app images were rendered from the Flutter widgets in `C:\Users\efeay\Desktop\softeng\Flutter\gym_tracker` using their real fonts and demo data. They show the current home, workout, and progress screens in dark and light mode.

The Flutter app can upload photos for progress comparison, but it does not generate a 3D avatar from photos. The interactive 3D model asset exists in the project, while its home-screen view is currently commented out. The landing page labels photo-based avatar creation as planned.

Use the navbar switch to choose light or dark mode. The preference is saved in browser storage when available.

The language button beside it switches the page between English and Turkish, including the preview, navigation, and accessibility labels. Its preference is also saved locally. The header logo reloads `index.html`.

`theme.css` maps the landing page to the dark and light `GymColors` palette from `lib/core/theme/gym_theme.dart` in the companion Flutter app.

Open `index.html` directly, or serve this folder with any static web server. For example:

```sh
python -m http.server 8000 --directory landing
```

Then visit `http://localhost:8000`. No build step or external assets are required.
