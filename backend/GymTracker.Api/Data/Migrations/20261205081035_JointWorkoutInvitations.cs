using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class JointWorkoutInvitations : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "joint_workout_invitations",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    scheduled_session_id = table.Column<Guid>(type: "uuid", nullable: false),
                    invitee_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    status = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                    created_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    responded_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_joint_workout_invitations", x => x.id);
                    table.CheckConstraint("ck_joint_workout_invitations_status", "status IN ('pending', 'accepted', 'declined')");
                    table.ForeignKey(
                        name: "FK_joint_workout_invitations_scheduled_sessions_scheduled_sess~",
                        column: x => x.scheduled_session_id,
                        principalTable: "scheduled_sessions",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_joint_workout_invitations_user_accounts_invitee_uid",
                        column: x => x.invitee_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_joint_workout_invitations_invitee_uid_created_at_utc",
                table: "joint_workout_invitations",
                columns: new[] { "invitee_uid", "created_at_utc" });

            migrationBuilder.CreateIndex(
                name: "IX_joint_workout_invitations_scheduled_session_id_invitee_uid",
                table: "joint_workout_invitations",
                columns: new[] { "scheduled_session_id", "invitee_uid" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "joint_workout_invitations");
        }
    }
}
