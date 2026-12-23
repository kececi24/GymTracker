using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class GymStoryAndAiContext : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "ai_internal_review",
                table: "user_accounts",
                type: "character varying(2000)",
                maxLength: 2000,
                nullable: true);

            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "ai_internal_review_updated_at_utc",
                table: "user_accounts",
                type: "timestamp with time zone",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "gym_story",
                table: "user_accounts",
                type: "character varying(1500)",
                maxLength: 1500,
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "gym_story_profile_viewed",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: false);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "ai_internal_review",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "ai_internal_review_updated_at_utc",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "gym_story",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "gym_story_profile_viewed",
                table: "user_accounts");
        }
    }
}
