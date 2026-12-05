using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations;

[DbContext(typeof(GymTrackerDbContext))]
[Migration("20261206120000_PlanAndCoach")]
public sealed class PlanAndCoach : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<Guid>("program_version_id", "scheduled_sessions", "uuid", nullable: true);
        migrationBuilder.AddColumn<int>("reminder_lead_minutes", "scheduled_sessions", "integer", nullable: false, defaultValue: 30);
        migrationBuilder.AddColumn<Guid>("completed_workout_id", "scheduled_sessions", "uuid", nullable: true);
        migrationBuilder.AddColumn<DateTimeOffset>("reminder_sent_at_utc", "scheduled_sessions", "timestamp with time zone", nullable: true);
        migrationBuilder.CreateIndex("IX_scheduled_sessions_program_version_id", "scheduled_sessions", "program_version_id");
        migrationBuilder.CreateIndex("IX_scheduled_sessions_completed_workout_id", "scheduled_sessions", "completed_workout_id");
        migrationBuilder.AddForeignKey("FK_scheduled_sessions_program_versions_program_version_id", "scheduled_sessions", "program_version_id", "program_versions", principalColumn: "id", onDelete: ReferentialAction.Restrict);
        migrationBuilder.AddForeignKey("FK_scheduled_sessions_workout_records_completed_workout_id", "scheduled_sessions", "completed_workout_id", "workout_records", principalColumn: "id", onDelete: ReferentialAction.Restrict);
        migrationBuilder.CreateTable("coach_conversations", table => new
        {
            id = table.Column<Guid>(type: "uuid", nullable: false),
            owner_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
            created_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
            updated_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
        }, constraints: table =>
        {
            table.PrimaryKey("PK_coach_conversations", x => x.id);
            table.ForeignKey("FK_coach_conversations_user_accounts_owner_uid", x => x.owner_uid,
                "user_accounts", "firebase_uid", onDelete: ReferentialAction.Cascade);
        });
        migrationBuilder.CreateIndex("IX_coach_conversations_owner_uid_updated_at_utc", "coach_conversations", new[] { "owner_uid", "updated_at_utc" });
        migrationBuilder.CreateTable("coach_messages", table => new
        {
            id = table.Column<Guid>(type: "uuid", nullable: false),
            conversation_id = table.Column<Guid>(type: "uuid", nullable: false),
            role = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
            text = table.Column<string>(type: "character varying(4000)", maxLength: 4000, nullable: false),
            created_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
        }, constraints: table =>
        {
            table.PrimaryKey("PK_coach_messages", x => x.id);
            table.ForeignKey("FK_coach_messages_coach_conversations_conversation_id", x => x.conversation_id,
                "coach_conversations", "id", onDelete: ReferentialAction.Cascade);
        });
        migrationBuilder.CreateIndex("IX_coach_messages_conversation_id_created_at_utc", "coach_messages", new[] { "conversation_id", "created_at_utc" });
        migrationBuilder.CreateTable("device_tokens", table => new
        {
            token = table.Column<string>(type: "character varying(512)", maxLength: 512, nullable: false),
            owner_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
            updated_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
        }, constraints: table =>
        {
            table.PrimaryKey("PK_device_tokens", x => x.token);
            table.ForeignKey("FK_device_tokens_user_accounts_owner_uid", x => x.owner_uid,
                "user_accounts", "firebase_uid", onDelete: ReferentialAction.Cascade);
        });
        migrationBuilder.CreateIndex("IX_device_tokens_owner_uid", "device_tokens", "owner_uid");
    }

    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable("coach_messages");
        migrationBuilder.DropTable("device_tokens");
        migrationBuilder.DropTable("coach_conversations");
        migrationBuilder.DropForeignKey("FK_scheduled_sessions_program_versions_program_version_id", "scheduled_sessions");
        migrationBuilder.DropForeignKey("FK_scheduled_sessions_workout_records_completed_workout_id", "scheduled_sessions");
        migrationBuilder.DropIndex("IX_scheduled_sessions_program_version_id", "scheduled_sessions");
        migrationBuilder.DropIndex("IX_scheduled_sessions_completed_workout_id", "scheduled_sessions");
        migrationBuilder.DropColumn("program_version_id", "scheduled_sessions");
        migrationBuilder.DropColumn("reminder_lead_minutes", "scheduled_sessions");
        migrationBuilder.DropColumn("completed_workout_id", "scheduled_sessions");
        migrationBuilder.DropColumn("reminder_sent_at_utc", "scheduled_sessions");
    }
}
