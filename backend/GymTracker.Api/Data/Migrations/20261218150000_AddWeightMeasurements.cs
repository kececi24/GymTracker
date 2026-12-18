using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using Npgsql.EntityFrameworkCore.PostgreSQL.Metadata;

#nullable disable

namespace GymTracker.Api.Data.Migrations;

[DbContext(typeof(GymTrackerDbContext))]
[Migration("20261218150000_AddWeightMeasurements")]
public partial class AddWeightMeasurements : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "weight_measurements",
            columns: table => new
            {
                id = table.Column<long>(type: "bigint", nullable: false)
                    .Annotation("Npgsql:ValueGenerationStrategy", NpgsqlValueGenerationStrategy.IdentityByDefaultColumn),
                owner_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                measured_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                weight_kg = table.Column<decimal>(type: "numeric(5,2)", precision: 5, scale: 2, nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_weight_measurements", x => x.id);
                table.ForeignKey(
                    name: "FK_weight_measurements_user_accounts_owner_uid",
                    column: x => x.owner_uid,
                    principalTable: "user_accounts",
                    principalColumn: "firebase_uid",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_weight_measurements_owner_uid_measured_at_utc",
            table: "weight_measurements",
            columns: new[] { "owner_uid", "measured_at_utc" });

        // Existing profiles have no historical timestamp for their weight.
        migrationBuilder.Sql("""
            INSERT INTO weight_measurements (owner_uid, measured_at_utc, weight_kg)
            SELECT firebase_uid, CURRENT_TIMESTAMP, weight_kg
            FROM user_accounts
            WHERE weight_kg IS NOT NULL;
            """);
    }

    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(name: "weight_measurements");
    }
}
