# Exercise illustration credits

The exercise detail screen shows paired demonstration images when the exercise's GymTracker ID has a verified match. The Flutter app bundles the images for use offline and displays the source and license in the illustration credits. An exercise without a match shows its instructions directly.

The illustrations come from [Everkinetic](https://github.com/everkinetic/data/tree/446bb9a3d0c3beb6b84f7c9d77dfc8af707a2ab6). GymTracker resized the PNGs to fit within 640 × 640 pixels and converted them to WebP. These adapted images remain under [Creative Commons Attribution-ShareAlike 4.0 International](https://creativecommons.org/licenses/by-sa/4.0/). Most files come from `src/images-web` at that revision. The concentration curl pair comes from `dist/png/0220-relaxation.png` and `dist/png/0220-tension.png` and uses the app's pair naming. A copy of the source license ships with the assets.

The [match table](../../mobile/lib/features/workouts/domain/exercise_illustrations.dart) uses stable GymTracker IDs. Exercise data continues to come from Free Exercise DB. Its maintainers document [separate and uncertain rights for the upstream photos](https://github.com/yuhonas/free-exercise-db#license--attribution).
