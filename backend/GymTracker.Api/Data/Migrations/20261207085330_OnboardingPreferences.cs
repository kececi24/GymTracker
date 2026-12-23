using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class OnboardingPreferences : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "default_reminder_lead_minutes",
                table: "user_accounts",
                type: "integer",
                nullable: false,
                defaultValue: 30);

            migrationBuilder.AddColumn<string>(
                name: "preferred_training_styles",
                table: "user_accounts",
                type: "character varying(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "theme_preference",
                table: "user_accounts",
                type: "character varying(16)",
                maxLength: 16,
                nullable: false,
                defaultValue: "dark");

            migrationBuilder.AddColumn<bool>(
                name: "workout_reminders_enabled",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "default_reminder_lead_minutes",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "preferred_training_styles",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "theme_preference",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "workout_reminders_enabled",
                table: "user_accounts");
        }
    }
}
