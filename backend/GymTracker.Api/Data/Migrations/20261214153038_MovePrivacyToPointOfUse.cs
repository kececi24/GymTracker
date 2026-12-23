using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class MovePrivacyToPointOfUse : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "allow_tracking",
                table: "user_accounts");

            migrationBuilder.AlterColumn<bool>(
                name: "allow_friend_requests",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: false,
                oldClrType: typeof(bool),
                oldType: "boolean",
                oldDefaultValue: true);

            migrationBuilder.Sql("UPDATE user_accounts SET allow_friend_requests = FALSE;");

            migrationBuilder.AddColumn<bool>(
                name: "friend_requests_prompt_answered",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<bool>(
                name: "workout_sharing_prompt_dismissed",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: false);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "friend_requests_prompt_answered",
                table: "user_accounts");

            migrationBuilder.DropColumn(
                name: "workout_sharing_prompt_dismissed",
                table: "user_accounts");

            migrationBuilder.AlterColumn<bool>(
                name: "allow_friend_requests",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: true,
                oldClrType: typeof(bool),
                oldType: "boolean",
                oldDefaultValue: false);

            migrationBuilder.AddColumn<bool>(
                name: "allow_tracking",
                table: "user_accounts",
                type: "boolean",
                nullable: false,
                defaultValue: false);
        }
    }
}
