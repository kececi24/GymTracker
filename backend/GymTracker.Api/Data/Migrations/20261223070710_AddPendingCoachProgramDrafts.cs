using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddPendingCoachProgramDrafts : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "coach_program_drafts",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    conversation_id = table.Column<Guid>(type: "uuid", nullable: false),
                    proposal_json = table.Column<string>(type: "text", nullable: false),
                    created_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    position = table.Column<int>(type: "integer", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_coach_program_drafts", x => x.id);
                    table.ForeignKey(
                        name: "FK_coach_program_drafts_coach_conversations_conversation_id",
                        column: x => x.conversation_id,
                        principalTable: "coach_conversations",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_coach_program_drafts_conversation_id_created_at_utc_position",
                table: "coach_program_drafts",
                columns: new[] { "conversation_id", "created_at_utc", "position" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "coach_program_drafts");
        }
    }
}
