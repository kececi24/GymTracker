using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddPlayModerationAndCommunitySafety : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "community_terms_acceptances",
                columns: table => new
                {
                    user_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    version = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    accepted_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_community_terms_acceptances", x => x.user_uid);
                    table.ForeignKey(
                        name: "FK_community_terms_acceptances_user_accounts_user_uid",
                        column: x => x.user_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "moderation_audits",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    ReportId = table.Column<Guid>(type: "uuid", nullable: true),
                    ActorUid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    Action = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                    OccurredAtUtc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    PreviousStatus = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: true),
                    Status = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: true),
                    PreviousAssignee = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: true),
                    Assignee = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: true),
                    Disposition = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: true),
                    Reason = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_moderation_audits", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "moderation_reports",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    ReporterUid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    SubjectUid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    Source = table.Column<string>(type: "character varying(8)", maxLength: 8, nullable: false),
                    TargetType = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                    TargetId = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    GroupId = table.Column<Guid>(type: "uuid", nullable: true),
                    Reason = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    TargetCreatedAtUtc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    CoachPurpose = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: true),
                    CreatedAtUtc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    UpdatedAtUtc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    Status = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                    Assignee = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: true),
                    Disposition = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: true),
                    DecisionReason = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: true),
                    Version = table.Column<int>(type: "integer", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_moderation_reports", x => x.Id);
                    table.ForeignKey(
                        name: "FK_moderation_reports_user_accounts_ReporterUid",
                        column: x => x.ReporterUid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_moderation_reports_user_accounts_SubjectUid",
                        column: x => x.SubjectUid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "user_blocks",
                columns: table => new
                {
                    blocker_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    blocked_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    created_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_user_blocks", x => new { x.blocker_uid, x.blocked_uid });
                    table.CheckConstraint("ck_user_blocks_distinct", "blocker_uid <> blocked_uid");
                    table.ForeignKey(
                        name: "FK_user_blocks_user_accounts_blocked_uid",
                        column: x => x.blocked_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_user_blocks_user_accounts_blocker_uid",
                        column: x => x.blocker_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_moderation_audits_OccurredAtUtc",
                table: "moderation_audits",
                column: "OccurredAtUtc");

            migrationBuilder.CreateIndex(
                name: "IX_moderation_audits_ReportId_OccurredAtUtc",
                table: "moderation_audits",
                columns: new[] { "ReportId", "OccurredAtUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_moderation_reports_Assignee",
                table: "moderation_reports",
                column: "Assignee");

            migrationBuilder.CreateIndex(
                name: "IX_moderation_reports_CreatedAtUtc",
                table: "moderation_reports",
                column: "CreatedAtUtc");

            migrationBuilder.CreateIndex(
                name: "IX_moderation_reports_Status_Source_CreatedAtUtc",
                table: "moderation_reports",
                columns: new[] { "Status", "Source", "CreatedAtUtc" });

            migrationBuilder.CreateIndex(
                name: "IX_moderation_reports_SubjectUid",
                table: "moderation_reports",
                column: "SubjectUid");

            migrationBuilder.CreateIndex(
                name: "ux_moderation_reports_reporter_target",
                table: "moderation_reports",
                columns: new[] { "ReporterUid", "TargetType", "TargetId" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_user_blocks_blocked_uid",
                table: "user_blocks",
                column: "blocked_uid");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "community_terms_acceptances");

            migrationBuilder.DropTable(
                name: "moderation_audits");

            migrationBuilder.DropTable(
                name: "moderation_reports");

            migrationBuilder.DropTable(
                name: "user_blocks");
        }
    }
}
