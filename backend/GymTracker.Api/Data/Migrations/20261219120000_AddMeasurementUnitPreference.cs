using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

namespace GymTracker.Api.Data.Migrations;

[DbContext(typeof(GymTrackerDbContext))]
[Migration("20261219120000_AddMeasurementUnitPreference")]
public sealed class AddMeasurementUnitPreference : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<string>(
            name: "measurement_unit_preference",
            table: "user_accounts",
            type: "character varying(8)",
            maxLength: 8,
            nullable: false,
            defaultValue: "auto");
    }

    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropColumn(name: "measurement_unit_preference", table: "user_accounts");
    }
}
