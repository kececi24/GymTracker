using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddExerciseTargets : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "is_selectable",
                table: "exercises",
                type: "boolean",
                nullable: false,
                defaultValue: true);

            migrationBuilder.AddColumn<string>(
                name: "primary_target_id",
                table: "exercises",
                type: "character varying(24)",
                maxLength: 24,
                nullable: false,
                defaultValue: "full-body");

            migrationBuilder.AddColumn<string[]>(
                name: "secondary_target_ids",
                table: "exercises",
                type: "text[]",
                nullable: false,
                defaultValueSql: "ARRAY[]::text[]");

            migrationBuilder.CreateIndex(
                name: "IX_exercises_primary_target_id",
                table: "exercises",
                column: "primary_target_id");
            BackfillTargets(migrationBuilder);
        }

        private static void BackfillTargets(MigrationBuilder migrationBuilder)
        {
            using var stream = typeof(AddExerciseTargets).Assembly
                .GetManifestResourceStream("ExerciseTargetReview.json")
                ?? throw new InvalidOperationException("The exercise target review is missing.");
            using var reader = new StreamReader(stream);
            var snapshot = reader.ReadToEnd();
            if (snapshot.Contains("$exercise_review$", StringComparison.Ordinal))
            {
                throw new InvalidOperationException("Unexpected SQL delimiter in the exercise review.");
            }

            migrationBuilder.Sql($$"""
                WITH targets(name, id) AS (
                    VALUES ('Abdominals', 'abs-core'), ('Abductors', 'hips'),
                           ('Adductors', 'leg'), ('Biceps', 'biceps'), ('Calves', 'calf'),
                           ('Pectorals', 'chest'), ('Forearms', 'forearm'), ('Glutes', 'hips'),
                           ('Hamstrings', 'leg'), ('Lats', 'back-wing'), ('Lower Back', 'erector-spinae'),
                           ('Middle Back', 'back-wing'), ('Neck', 'neck'), ('Quadriceps', 'leg'),
                           ('Deltoids', 'shoulder'), ('Trapezius', 'trapezius'), ('Triceps', 'triceps')
                ),
                classified AS (
                    SELECT e.id, COALESCE(
                        CASE WHEN e.category = 'Cardio' THEN 'cardio' ELSE t.id END,
                        CASE e.primary_muscle_group
                            WHEN 'Arms' THEN 'biceps' WHEN 'Back' THEN 'back-wing'
                            WHEN 'Chest' THEN 'chest' WHEN 'Core' THEN 'abs-core'
                            WHEN 'Legs' THEN 'leg' WHEN 'Neck' THEN 'neck'
                            WHEN 'Shoulders' THEN 'shoulder' ELSE 'full-body'
                        END) AS primary_id,
                        e.primary_muscles || e.secondary_muscles AS muscles
                    FROM exercises e
                    LEFT JOIN targets t ON t.name = e.primary_muscles[1]
                )
                UPDATE exercises e
                SET primary_target_id = classified.primary_id,
                    secondary_target_ids = ARRAY(
                        SELECT DISTINCT t.id FROM unnest(classified.muscles) AS muscle(name)
                        JOIN targets t ON t.name = muscle.name
                        WHERE t.id <> classified.primary_id ORDER BY t.id
                    ),
                    is_selectable = false
                FROM classified WHERE e.id = classified.id;

                UPDATE exercises e
                SET primary_target_id = reviewed."primaryTargetId",
                    secondary_target_ids = reviewed."secondaryTargetIds",
                    instructions = reviewed.instructions,
                    is_selectable = true
                FROM jsonb_to_recordset($exercise_review${{snapshot}}$exercise_review$::jsonb) AS reviewed(
                    "exerciseId" text, "primaryTargetId" text, "secondaryTargetIds" text[], instructions text[]
                )
                WHERE e.id = reviewed."exerciseId";

                ALTER TABLE exercises ADD CONSTRAINT ck_exercises_primary_target_id CHECK (
                    primary_target_id IN ('neck', 'trapezius', 'shoulder', 'chest', 'back-wing', 'erector-spinae',
                        'biceps', 'triceps', 'forearm', 'abs-core', 'leg', 'calf', 'hips', 'cardio', 'full-body')
                );
                ALTER TABLE exercises ADD CONSTRAINT ck_exercises_secondary_target_ids CHECK (
                    secondary_target_ids <@ ARRAY['neck', 'trapezius', 'shoulder', 'chest', 'back-wing',
                        'erector-spinae', 'biceps', 'triceps', 'forearm', 'abs-core', 'leg', 'calf', 'hips',
                        'cardio', 'full-body'] AND NOT (primary_target_id = ANY(secondary_target_ids))
                );
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                ALTER TABLE exercises DROP CONSTRAINT ck_exercises_secondary_target_ids,
                                      DROP CONSTRAINT ck_exercises_primary_target_id;
                UPDATE exercises SET instructions = ARRAY[]::text[] WHERE id = 'walking-lunge';
                """);

            migrationBuilder.DropIndex(
                name: "IX_exercises_primary_target_id",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "is_selectable",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "primary_target_id",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "secondary_target_ids",
                table: "exercises");
        }
    }
}
