using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class GoalsPrivacyAndAvatar : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "allow_friend_requests",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: true);

            migrationBuilder.AddColumn<bool>(
                name: "allow_tracking",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<bool>(
                name: "allow_workout_sharing",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<byte[]>(
                name: "avatar_bytes",
                table: "user_accounts",
                type: "bytea",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "user_goals",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    owner_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    goal_type = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    title = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    target_metric = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: true),
                    target_date = table.Column<DateOnly>(type: "date", nullable: true),
                    is_primary = table.Column<bool>(type: "boolean", nullable: false, defaultValue: false),
                    is_active = table.Column<bool>(type: "boolean", nullable: false, defaultValue: true),
                    created_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    updated_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_user_goals", x => x.id);
                    table.CheckConstraint("chk_user_goals_goal_type", "goal_type IN ('Strength', 'Hypertrophy', 'Endurance')");
                    table.ForeignKey(
                        name: "FK_user_goals_user_accounts_owner_uid",
                        column: x => x.owner_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.AddCheckConstraint(
                name: "chk_user_accounts_reminder_lead",
                table: "user_accounts",
                sql: "default_reminder_lead_minutes >= 0 AND default_reminder_lead_minutes <= 1440");

            migrationBuilder.CreateIndex(
                name: "IX_user_goals_owner_primary",
                table: "user_goals",
                column: "owner_uid",
                unique: true,
                filter: "is_primary = TRUE");

            migrationBuilder.CreateIndex(
                name: "IX_user_goals_owner_uid_is_active_updated_at_utc",
                table: "user_goals",
                columns: new[] { "owner_uid", "is_active", "updated_at_utc" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "user_goals");

            migrationBuilder.DropCheckConstraint(
                name: "chk_user_accounts_reminder_lead",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "allow_friend_requests",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "allow_tracking",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "allow_workout_sharing",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "avatar_bytes",
                table: "user_accounts");
        }
    }
}
