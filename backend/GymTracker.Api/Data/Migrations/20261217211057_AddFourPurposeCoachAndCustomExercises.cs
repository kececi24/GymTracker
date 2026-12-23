using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddFourPurposeCoachAndCustomExercises : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "owner_uid",
                table: "exercises",
                type: "character varying(128)",
                maxLength: 128,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "purpose",
                table: "coach_conversations",
                type: "character varying(32)",
                maxLength: 32,
                nullable: false,
                defaultValue: "legacy");

            migrationBuilder.CreateTable(
                name: "coach_purpose_permissions",
                columns: table => new
                {
                    owner_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    purpose = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    status = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                    updated_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_coach_purpose_permissions", x => new { x.owner_uid, x.purpose });
                    table.CheckConstraint("ck_coach_purpose_permissions_purpose", "purpose IN ('logging', 'insights', 'nutrition', 'program_creation')");
                    table.CheckConstraint("ck_coach_purpose_permissions_status", "status IN ('granted', 'declined', 'revoked')");
                    table.ForeignKey(
                        name: "FK_coach_purpose_permissions_user_accounts_owner_uid",
                        column: x => x.owner_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "barbell-back-squat",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "barbell-bench-press",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "barbell-bent-over-row",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "cable-chest-fly",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "cable-woodchopper",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "conventional-deadlift",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "dumbbell-bicep-curl",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "dumbbell-lateral-raise",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "face-pull",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "hanging-leg-raise",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "incline-dumbbell-press",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "lat-pulldown",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "leg-press",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "overhead-barbell-press",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "parallel-bar-dip",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "pull-up",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "push-up",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "romanian-deadlift",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "tricep-rope-pushdown",
                column: "owner_uid",
                value: null);

            migrationBuilder.UpdateData(
                table: "exercises",
                keyColumn: "id",
                keyValue: "walking-lunge",
                column: "owner_uid",
                value: null);

            migrationBuilder.CreateIndex(
                name: "ix_exercises_owner_uid",
                table: "exercises",
                column: "owner_uid",
                filter: "owner_uid IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "ux_coach_conversations_owner_active_purpose",
                table: "coach_conversations",
                columns: new[] { "owner_uid", "purpose" },
                unique: true,
                filter: "purpose IN ('logging', 'insights', 'nutrition', 'program_creation')");

            migrationBuilder.AddCheckConstraint(
                name: "ck_coach_conversations_purpose",
                table: "coach_conversations",
                sql: "purpose IN ('logging', 'insights', 'nutrition', 'program_creation', 'legacy')");

            migrationBuilder.AddForeignKey(
                name: "FK_exercises_user_accounts_owner_uid",
                table: "exercises",
                column: "owner_uid",
                principalTable: "user_accounts",
                principalColumn: "firebase_uid",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_exercises_user_accounts_owner_uid",
                table: "exercises");

            migrationBuilder.DropTable(
                name: "coach_purpose_permissions");

            migrationBuilder.DropIndex(
                name: "ix_exercises_owner_uid",
                table: "exercises");

            migrationBuilder.DropIndex(
                name: "ux_coach_conversations_owner_active_purpose",
                table: "coach_conversations");

            migrationBuilder.DropCheckConstraint(
                name: "ck_coach_conversations_purpose",
                table: "coach_conversations");

            migrationBuilder.DropColumn(
                name: "owner_uid",
                table: "exercises");

            migrationBuilder.DropColumn(
                name: "purpose",
                table: "coach_conversations");
        }
    }
}
