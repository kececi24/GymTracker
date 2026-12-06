using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations;

[DbContext(typeof(GymTrackerDbContext))]
[Migration("20261206130000_CoachMessageImages")]
public sealed class CoachMessageImages : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<byte[]>(
            name: "image_bytes", table: "coach_messages", type: "bytea", nullable: true);
        migrationBuilder.AddColumn<string>(
            name: "image_mime_type", table: "coach_messages",
            type: "character varying(32)", maxLength: 32, nullable: true);
    }

    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropColumn(name: "image_bytes", table: "coach_messages");
        migrationBuilder.DropColumn(name: "image_mime_type", table: "coach_messages");
    }
}
