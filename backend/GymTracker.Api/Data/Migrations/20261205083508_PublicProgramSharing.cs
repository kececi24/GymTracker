using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace GymTracker.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class PublicProgramSharing : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(
                name: "published_version_id",
                table: "training_programs",
                type: "uuid",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "program_import_operations",
                columns: table => new
                {
                    owner_uid = table.Column<string>(type: "character varying(128)", maxLength: 128, nullable: false),
                    idempotency_key = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    source_program_id = table.Column<Guid>(type: "uuid", nullable: false),
                    imported_program_id = table.Column<Guid>(type: "uuid", nullable: false),
                    created_at_utc = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_program_import_operations", x => new { x.owner_uid, x.idempotency_key });
                    table.ForeignKey(
                        name: "FK_program_import_operations_training_programs_imported_progra~",
                        column: x => x.imported_program_id,
                        principalTable: "training_programs",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_program_import_operations_user_accounts_owner_uid",
                        column: x => x.owner_uid,
                        principalTable: "user_accounts",
                        principalColumn: "firebase_uid",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_training_programs_publication_page",
                table: "training_programs",
                column: "id",
                filter: "published_version_id IS NOT NULL AND is_archived = FALSE");

            migrationBuilder.CreateIndex(
                name: "IX_program_import_operations_imported_program_id",
                table: "program_import_operations",
                column: "imported_program_id",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "program_import_operations");

            migrationBuilder.DropIndex(
                name: "IX_training_programs_publication_page",
                table: "training_programs");

            migrationBuilder.DropColumn(
                name: "published_version_id",
                table: "training_programs");
        }
    }
}
