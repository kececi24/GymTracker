using GymTracker.Api.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations;

[DbContext(typeof(GymTrackerDbContext))]
[Migration("20261207000000_DeviceResourceRegistration")]
public sealed class DeviceResourceRegistration : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropPrimaryKey(
            name: "PK_device_tokens",
            table: "device_tokens");

        migrationBuilder.AddColumn<Guid>(
            name: "id",
            table: "device_tokens",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "platform",
            table: "device_tokens",
            type: "character varying(32)",
            maxLength: 32,
            nullable: false,
            defaultValue: "android");

        migrationBuilder.AddColumn<DateTimeOffset>(
            name: "created_at_utc",
            table: "device_tokens",
            type: "timestamp with time zone",
            nullable: true);

        migrationBuilder.Sql(
            "UPDATE device_tokens SET id = gen_random_uuid() WHERE id IS NULL;");
        migrationBuilder.Sql(
            "UPDATE device_tokens SET created_at_utc = updated_at_utc WHERE created_at_utc IS NULL;");

        migrationBuilder.AlterColumn<Guid>(
            name: "id",
            table: "device_tokens",
            type: "uuid",
            nullable: false,
            oldClrType: typeof(Guid),
            oldType: "uuid",
            oldNullable: true);

        migrationBuilder.AlterColumn<DateTimeOffset>(
            name: "created_at_utc",
            table: "device_tokens",
            type: "timestamp with time zone",
            nullable: false,
            oldClrType: typeof(DateTimeOffset),
            oldType: "timestamp with time zone",
            oldNullable: true);

        migrationBuilder.AddPrimaryKey(
            name: "PK_device_tokens",
            table: "device_tokens",
            column: "id");

        migrationBuilder.CreateIndex(
            name: "IX_device_tokens_token",
            table: "device_tokens",
            column: "token",
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_device_tokens_updated_at_utc",
            table: "device_tokens",
            column: "updated_at_utc");
    }

    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropIndex(
            name: "IX_device_tokens_token",
            table: "device_tokens");

        migrationBuilder.DropIndex(
            name: "IX_device_tokens_updated_at_utc",
            table: "device_tokens");

        migrationBuilder.DropPrimaryKey(
            name: "PK_device_tokens",
            table: "device_tokens");

        migrationBuilder.DropColumn(
            name: "id",
            table: "device_tokens");

        migrationBuilder.DropColumn(
            name: "platform",
            table: "device_tokens");

        migrationBuilder.DropColumn(
            name: "created_at_utc",
            table: "device_tokens");

        migrationBuilder.AddPrimaryKey(
            name: "PK_device_tokens",
            table: "device_tokens",
            column: "token");
    }
}
