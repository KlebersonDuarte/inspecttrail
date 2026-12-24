using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace InspectTrail.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class DeleteExpiredInspections : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "fk_receipts_inspections_inspection_id",
                table: "receipts");

            migrationBuilder.CreateTable(
                name: "deletions",
                columns: table => new
                {
                    inspection_id = table.Column<Guid>(type: "uuid", nullable: false),
                    deleted_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    files_deleted_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_deletions", x => x.inspection_id);
                });

            migrationBuilder.CreateIndex(
                name: "ix_deletions_deleted_at",
                table: "deletions",
                column: "deleted_at",
                filter: "files_deleted_at IS NULL");

            migrationBuilder.Sql("""
                CREATE OR REPLACE FUNCTION refuse_evidence_change() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                  IF TG_OP = 'DELETE' AND TG_TABLE_NAME <> 'receipts'
                     AND current_setting('inspecttrail.retention', true) = 'on' THEN
                    RETURN OLD;
                  END IF;
                  IF TG_OP = 'UPDATE' THEN
                    IF TG_TABLE_NAME = 'inspections' THEN
                      IF OLD.status = 'receiving' THEN
                        OLD.status := NEW.status;
                        OLD.submitted_at := NEW.submitted_at;
                        OLD.abandoned_at := NEW.abandoned_at;
                      END IF;
                    ELSIF TG_TABLE_NAME = 'evidence_files' THEN
                      IF OLD.stored_at IS NULL THEN
                        OLD.stored_at := NEW.stored_at;
                      END IF;
                    ELSIF TG_TABLE_NAME = 'devices' THEN
                      OLD.revoked_at := NEW.revoked_at;
                    END IF;
                    IF TG_TABLE_NAME IN ('inspections', 'evidence_files', 'devices')
                       AND OLD IS NOT DISTINCT FROM NEW THEN
                      RETURN NEW;
                    END IF;
                  END IF;
                  RAISE EXCEPTION 'A received inspection cannot change.' USING ERRCODE = 'restrict_violation';
                END $$;

                REVOKE INSERT, UPDATE ON deletions FROM inspecttrail_app;
                REVOKE UPDATE ON receipts FROM inspecttrail_app;
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                CREATE OR REPLACE FUNCTION refuse_evidence_change() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                  IF TG_OP = 'UPDATE' THEN
                    IF TG_TABLE_NAME = 'inspections' THEN
                      IF OLD.status = 'receiving' THEN
                        OLD.status := NEW.status;
                        OLD.submitted_at := NEW.submitted_at;
                        OLD.abandoned_at := NEW.abandoned_at;
                      END IF;
                    ELSIF TG_TABLE_NAME = 'evidence_files' THEN
                      IF OLD.stored_at IS NULL THEN
                        OLD.stored_at := NEW.stored_at;
                      END IF;
                    ELSIF TG_TABLE_NAME = 'devices' THEN
                      OLD.revoked_at := NEW.revoked_at;
                    END IF;
                    IF TG_TABLE_NAME IN ('inspections', 'evidence_files', 'devices')
                       AND OLD IS NOT DISTINCT FROM NEW THEN
                      RETURN NEW;
                    END IF;
                  END IF;
                  RAISE EXCEPTION 'A received inspection cannot change.' USING ERRCODE = 'restrict_violation';
                END $$;
                GRANT UPDATE ON receipts TO inspecttrail_app;
                """);

            migrationBuilder.DropTable(
                name: "deletions");

            migrationBuilder.AddForeignKey(
                name: "fk_receipts_inspections_inspection_id",
                table: "receipts",
                column: "inspection_id",
                principalTable: "inspections",
                principalColumn: "id",
                onDelete: ReferentialAction.Restrict);
        }
    }
}
