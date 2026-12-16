using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class ExpandExerciseCatalogue : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "difficulty",
                table: "exercises",
                type: "character varying(32)",
                maxLength: 32,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "force",
                table: "exercises",
                type: "character varying(32)",
                maxLength: 32,
                nullable: true);

            migrationBuilder.AddColumn<string[]>(
                name: "instructions",
                table: "exercises",
                type: "text[]",
                nullable: false,
                defaultValueSql: "ARRAY[]::text[]");

            migrationBuilder.AddColumn<string>(
                name: "mechanic",
                table: "exercises",
                type: "character varying(32)",
                maxLength: 32,
                nullable: true);

            migrationBuilder.AddColumn<string[]>(
                name: "primary_muscles",
                table: "exercises",
                type: "text[]",
                nullable: false,
                defaultValueSql: "ARRAY[]::text[]");

            migrationBuilder.AddColumn<string[]>(
                name: "secondary_muscles",
                table: "exercises",
                type: "text[]",
                nullable: false,
                defaultValueSql: "ARRAY[]::text[]");

            migrationBuilder.AddColumn<string>(
                name: "source_id",
                table: "exercises",
                type: "character varying(120)",
                maxLength: 120,
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_exercises_source_id",
                table: "exercises",
                column: "source_id",
                unique: true);

            ImportFreeExerciseDb(migrationBuilder);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            // Foreign keys protect saved workouts and programs from a destructive rollback.
            migrationBuilder.Sql("DELETE FROM exercises WHERE source_id IS NOT NULL AND id LIKE 'fedb-%';");

            migrationBuilder.DropIndex(
                name: "IX_exercises_source_id",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "difficulty",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "force",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "instructions",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "mechanic",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "primary_muscles",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "secondary_muscles",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "source_id",
                table: "exercises");
        }

        private static void ImportFreeExerciseDb(MigrationBuilder migrationBuilder)
        {
            // An embedded versioned snapshot keeps deployment and migration scripts offline.
            using var stream = typeof(ExpandExerciseCatalogue).Assembly
                .GetManifestResourceStream("FreeExerciseDb-v1.1.0.json")
                ?? throw new InvalidOperationException("The Free Exercise DB snapshot is missing.");
            using var reader = new StreamReader(stream);
            var snapshot = reader.ReadToEnd();
            if (snapshot.Contains("$free_exercise_db$", StringComparison.Ordinal))
            {
                throw new InvalidOperationException("Unexpected SQL delimiter in the exercise snapshot.");
            }

            migrationBuilder.Sql($"""
                WITH legacy_ids(source_id, exercise_id) AS (
                    VALUES
                        ('Barbell_Squat', 'barbell-back-squat'),
                        ('Romanian_Deadlift', 'romanian-deadlift'),
                        ('Leg_Press', 'leg-press'),
                        ('Barbell_Bench_Press_-_Medium_Grip', 'barbell-bench-press'),
                        ('Incline_Dumbbell_Press', 'incline-dumbbell-press'),
                        ('Cable_Crossover', 'cable-chest-fly'),
                        ('Pushups', 'push-up'),
                        ('Barbell_Deadlift', 'conventional-deadlift'),
                        ('Bent_Over_Barbell_Row', 'barbell-bent-over-row'),
                        ('Wide-Grip_Lat_Pulldown', 'lat-pulldown'),
                        ('Pullups', 'pull-up'),
                        ('Standing_Military_Press', 'overhead-barbell-press'),
                        ('Side_Lateral_Raise', 'dumbbell-lateral-raise'),
                        ('Face_Pull', 'face-pull'),
                        ('Dumbbell_Bicep_Curl', 'dumbbell-bicep-curl'),
                        ('Triceps_Pushdown_-_Rope_Attachment', 'tricep-rope-pushdown'),
                        ('Dips_-_Triceps_Version', 'parallel-bar-dip'),
                        ('Hanging_Leg_Raise', 'hanging-leg-raise'),
                        ('Standing_Cable_Wood_Chop', 'cable-woodchopper')
                ),
                muscle_labels(source_name, label, muscle_group) AS (
                    VALUES
                        ('abdominals', 'Abdominals', 'Core'),
                        ('abductors', 'Abductors', 'Legs'),
                        ('adductors', 'Adductors', 'Legs'),
                        ('biceps', 'Biceps', 'Arms'),
                        ('calves', 'Calves', 'Legs'),
                        ('chest', 'Pectorals', 'Chest'),
                        ('forearms', 'Forearms', 'Arms'),
                        ('glutes', 'Glutes', 'Legs'),
                        ('hamstrings', 'Hamstrings', 'Legs'),
                        ('lats', 'Lats', 'Back'),
                        ('lower back', 'Lower Back', 'Back'),
                        ('middle back', 'Middle Back', 'Back'),
                        ('neck', 'Neck', 'Neck'),
                        ('quadriceps', 'Quadriceps', 'Legs'),
                        ('shoulders', 'Deltoids', 'Shoulders'),
                        ('traps', 'Trapezius', 'Back'),
                        ('triceps', 'Triceps', 'Arms')
                ),
                source AS (
                    SELECT *
                    FROM jsonb_to_recordset($free_exercise_db${snapshot}$free_exercise_db$::jsonb) AS rows(
                        id text, name text, equipment text, category text, level text, force text, mechanic text,
                        "primaryMuscles" text[], "secondaryMuscles" text[], instructions text[]
                    )
                )
                INSERT INTO exercises (
                    id, name, primary_muscle_group, category, default_equipment, description,
                    primary_muscles, secondary_muscles, difficulty, instructions, force, mechanic, source_id
                )
                SELECT
                    COALESCE(legacy.exercise_id, 'fedb-' || md5(source.id)),
                    source.name,
                    muscle.muscle_group,
                    CASE
                        WHEN source.category IN ('strength', 'powerlifting', 'olympic weightlifting', 'strongman')
                            THEN CASE WHEN source.equipment = 'body only' THEN 'Bodyweight' ELSE 'Resistance' END
                        ELSE initcap(source.category)
                    END,
                    CASE source.equipment
                        WHEN 'body only' THEN 'Bodyweight'
                        WHEN 'kettlebells' THEN 'Kettlebell'
                        WHEN 'bands' THEN 'Resistance Band'
                        ELSE initcap(source.equipment)
                    END,
                    format('%s exercise targeting %s.', initcap(source.category), array_to_string(source."primaryMuscles", ', ')),
                    ARRAY(
                        SELECT labels.label
                        FROM unnest(source."primaryMuscles") WITH ORDINALITY AS entry(name, position)
                        JOIN muscle_labels AS labels ON labels.source_name = entry.name
                        ORDER BY entry.position
                    ),
                    ARRAY(
                        SELECT labels.label
                        FROM unnest(source."secondaryMuscles") WITH ORDINALITY AS entry(name, position)
                        JOIN muscle_labels AS labels ON labels.source_name = entry.name
                        ORDER BY entry.position
                    ),
                    initcap(source.level),
                    COALESCE(source.instructions, ARRAY[]::text[]),
                    initcap(source.force),
                    initcap(source.mechanic),
                    source.id
                FROM source
                LEFT JOIN legacy_ids AS legacy ON legacy.source_id = source.id
                LEFT JOIN muscle_labels AS muscle ON muscle.source_name = source."primaryMuscles"[1]
                ON CONFLICT (id) DO UPDATE SET
                    primary_muscles = EXCLUDED.primary_muscles,
                    secondary_muscles = EXCLUDED.secondary_muscles,
                    difficulty = EXCLUDED.difficulty,
                    instructions = EXCLUDED.instructions,
                    force = EXCLUDED.force,
                    mechanic = EXCLUDED.mechanic,
                    source_id = EXCLUDED.source_id;
                """);
        }
    }
}
