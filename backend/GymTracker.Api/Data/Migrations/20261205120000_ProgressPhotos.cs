using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations;

[DbContext(typeof(GymTrackerDbContext))]
[Migration("20261205120000_ProgressPhotos")]
public sealed class ProgressPhotos : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "transformation_photos",
            columns: table => new
            {
                owner_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                pose = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                slot = table.Column<int>(type: "integer", nullable: false),
                taken_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                weight_kg = table.Column<decimal>(type: "numeric(5,2)", nullable: true),
                fat_percent = table.Column<decimal>(type: "numeric(5,2)", nullable: true),
                score = table.Column<int>(type: "integer", nullable: true),
                image_bytes = table.Column<byte[]>(type: "bytea", nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_transformation_photos", x => new { x.owner_uid, x.pose, x.slot });
                table.ForeignKey(
                    name: "FK_transformation_photos_user_accounts_owner_uid",
                    column: x => x.owner_uid,
                    principalTable: "user_accounts",
                    principalColumn: "firebase_uid",
                    onDelete: ReferentialAction.Cascade);
            });
    }

    protected override void Down(MigrationBuilder migrationBuilder) =>
        migrationBuilder.DropTable(name: "transformation_photos");
}
