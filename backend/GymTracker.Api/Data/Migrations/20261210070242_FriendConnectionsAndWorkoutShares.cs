using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class FriendConnectionsAndWorkoutShares : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "friend_connections",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    first_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    second_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    requested_by_first = table.Column<bool>(type: "boolean", nullable: false),
                    status = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                    requested_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_friend_connections", x => x.id);
                    table.CheckConstraint("ck_friend_connections_distinct_users", "first_uid <> second_uid");
                    table.CheckConstraint("ck_friend_connections_status", "status IN ('Pending', 'Accepted', 'Rejected')");
                    table.ForeignKey(
                        name: "FK_friend_connections_user_accounts_first_uid",
                        column: x => x.first_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_friend_connections_user_accounts_second_uid",
                        column: x => x.second_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "workout_shares",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    workout_id = table.Column<Guid>(type: "uuid", nullable: false),
                    friend_connection_id = table.Column<Guid>(type: "uuid", nullable: false),
                    recipient_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    shared_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    revoked_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_workout_shares", x => x.id);
                    table.ForeignKey(
                        name: "FK_workout_shares_friend_connections_friend_connection_id",
                        column: x => x.friend_connection_id,
                        principalTable: "friend_connections",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_workout_shares_user_accounts_recipient_uid",
                        column: x => x.recipient_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_workout_shares_workout_records_workout_id",
                        column: x => x.workout_id,
                        principalTable: "workout_records",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_friend_connections_first_uid_second_uid",
                table: "friend_connections",
                columns: new[] { "first_uid", "second_uid" },
                unique: true,
                filter: "status <> 'Rejected'");

            migrationBuilder.CreateIndex(
                name: "IX_friend_connections_second_uid",
                table: "friend_connections",
                column: "second_uid");

            migrationBuilder.CreateIndex(
                name: "IX_workout_shares_friend_connection_id",
                table: "workout_shares",
                column: "friend_connection_id");

            migrationBuilder.CreateIndex(
                name: "IX_workout_shares_recipient_uid",
                table: "workout_shares",
                column: "recipient_uid");

            migrationBuilder.CreateIndex(
                name: "IX_workout_shares_workout_id_recipient_uid",
                table: "workout_shares",
                columns: new[] { "workout_id", "recipient_uid" },
                unique: true,
                filter: "revoked_at_utc IS NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "workout_shares");

            migrationBuilder.DropTable(
                name: "friend_connections");
        }
    }
}
