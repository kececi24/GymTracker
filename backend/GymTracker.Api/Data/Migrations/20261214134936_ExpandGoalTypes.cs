using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class ExpandGoalTypes : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "chk_user_goals_goal_type",
                table: "user_goals");

            migrationBuilder.AddCheckConstraint(
                name: "chk_user_goals_goal_type",
                table: "user_goals",
                sql: "goal_type IN ('Strength', 'Hypertrophy', 'Endurance', 'FatLoss', 'OverallFitness')");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "chk_user_goals_goal_type",
                table: "user_goals");

            migrationBuilder.Sql(
                "UPDATE user_goals SET goal_type = 'Endurance' WHERE goal_type NOT IN ('Strength', 'Hypertrophy', 'Endurance');");

            migrationBuilder.AddCheckConstraint(
                name: "chk_user_goals_goal_type",
                table: "user_goals",
                sql: "goal_type IN ('Strength', 'Hypertrophy', 'Endurance')");
        }
    }
}
