using System;
using Microsoft.EntityFrameworkCore.Migrations;
using Npgsql.EntityFrameworkCore.PostgreSQL.Metadata;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddAccountDeletionAuditAndTombstones : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "account_deletion_audit_logs",
                columns: table => new
                {
                    deletion_id = table.Column<Guid>(type: "uuid", nullable: false),
                    sequence_number = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("Npgsql:ValueGenerationStrategy", NpgsqlValueGenerationStrategy.IdentityByDefaultColumn),
                    subject_uid_hash = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    email_hash = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    auth_provider = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    request_channel = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    actor_type = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    legal_basis = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    policy_version = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    reauthenticated_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    requested_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    db_erased_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    firebase_deleted_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    completed_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    status = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                    failure_code = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    erasure_manifest_json = table.Column<string>(type: "jsonb", nullable: false),
                    retention_expires_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    prev_record_hash = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    record_hash = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_account_deletion_audit_logs", x => x.deletion_id);
                });

            migrationBuilder.CreateTable(
                name: "deleted_account_tombstones",
                columns: table => new
                {
                    subject_uid_hash = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    deleted_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    expires_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_deleted_account_tombstones", x => x.subject_uid_hash);
                });

            migrationBuilder.CreateTable(
                name: "pending_firebase_deletions",
                columns: table => new
                {
                    deletion_id = table.Column<Guid>(type: "uuid", nullable: false),
                    firebase_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    attempt_count = table.Column<int>(type: "integer", nullable: false),
                    next_attempt_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    last_error_code = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: true),
                    created_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_pending_firebase_deletions", x => x.deletion_id);
                });

            migrationBuilder.CreateIndex(
                name: "IX_account_deletion_audit_logs_email_hash",
                table: "account_deletion_audit_logs",
                column: "email_hash");

            migrationBuilder.CreateIndex(
                name: "IX_account_deletion_audit_logs_requested_at_utc",
                table: "account_deletion_audit_logs",
                column: "requested_at_utc");

            migrationBuilder.CreateIndex(
                name: "IX_account_deletion_audit_logs_retention_expires_at_utc",
                table: "account_deletion_audit_logs",
                column: "retention_expires_at_utc");

            migrationBuilder.CreateIndex(
                name: "IX_account_deletion_audit_logs_sequence_number",
                table: "account_deletion_audit_logs",
                column: "sequence_number",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_account_deletion_audit_logs_status",
                table: "account_deletion_audit_logs",
                column: "status");

            migrationBuilder.CreateIndex(
                name: "IX_account_deletion_audit_logs_subject_uid_hash",
                table: "account_deletion_audit_logs",
                column: "subject_uid_hash");

            migrationBuilder.CreateIndex(
                name: "IX_deleted_account_tombstones_expires_at_utc",
                table: "deleted_account_tombstones",
                column: "expires_at_utc");

            migrationBuilder.CreateIndex(
                name: "IX_pending_firebase_deletions_next_attempt_at_utc",
                table: "pending_firebase_deletions",
                column: "next_attempt_at_utc");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "account_deletion_audit_logs");

            migrationBuilder.DropTable(
                name: "deleted_account_tombstones");

            migrationBuilder.DropTable(
                name: "pending_firebase_deletions");
        }
    }
}
