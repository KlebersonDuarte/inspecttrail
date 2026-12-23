using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace InspectTrail.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class SealEvidence : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                DO $$ BEGIN
                  IF EXISTS (SELECT FROM inspections) THEN
                    RAISE EXCEPTION 'The inspections of this database have no seal and cannot be carried over. '
                      'Keep a copy of the database and start with a new one.';
                  END IF;
                END $$;
                """);

            migrationBuilder.AddColumn<Guid>(
                name: "device_id",
                table: "inspections",
                type: "uuid",
                nullable: false);

            migrationBuilder.AddColumn<byte[]>(
                name: "signature",
                table: "inspections",
                type: "bytea",
                nullable: false);

            migrationBuilder.CreateTable(
                name: "devices",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    technician_id = table.Column<Guid>(type: "uuid", nullable: false),
                    public_key = table.Column<byte[]>(type: "bytea", nullable: false),
                    key_sha256 = table.Column<byte[]>(type: "bytea", nullable: false),
                    model = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: false),
                    registered_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    revoked_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_devices", x => x.id);
                    table.ForeignKey(
                        name: "fk_devices_users_technician_id",
                        column: x => x.technician_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "evidence_files",
                columns: table => new
                {
                    inspection_id = table.Column<Guid>(type: "uuid", nullable: false),
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    item_id = table.Column<Guid>(type: "uuid", nullable: true),
                    kind = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    type = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    size = table.Column<int>(type: "integer", nullable: false),
                    sha256 = table.Column<byte[]>(type: "bytea", nullable: false),
                    stored_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_evidence_files", x => new { x.inspection_id, x.id });
                    table.CheckConstraint("ck_evidence_files_kind", "kind IN ('photo', 'site_signature')");
                    table.ForeignKey(
                        name: "fk_evidence_files_checklist_items_item_id",
                        column: x => x.item_id,
                        principalTable: "checklist_items",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_evidence_files_inspections_inspection_id",
                        column: x => x.inspection_id,
                        principalTable: "inspections",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "receipts",
                columns: table => new
                {
                    sequence = table.Column<long>(type: "bigint", nullable: false),
                    inspection_id = table.Column<Guid>(type: "uuid", nullable: false),
                    content = table.Column<byte[]>(type: "bytea", nullable: false),
                    sha256 = table.Column<byte[]>(type: "bytea", nullable: false),
                    previous_sha256 = table.Column<byte[]>(type: "bytea", nullable: false),
                    signature = table.Column<byte[]>(type: "bytea", nullable: false),
                    key_id = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_receipts", x => x.sequence);
                    table.ForeignKey(
                        name: "fk_receipts_inspections_inspection_id",
                        column: x => x.inspection_id,
                        principalTable: "inspections",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "ix_inspections_device_id",
                table: "inspections",
                column: "device_id");

            migrationBuilder.CreateIndex(
                name: "ix_devices_technician_id_key_sha256",
                table: "devices",
                columns: new[] { "technician_id", "key_sha256" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_evidence_files_item_id",
                table: "evidence_files",
                column: "item_id");

            migrationBuilder.CreateIndex(
                name: "ix_receipts_inspection_id",
                table: "receipts",
                column: "inspection_id",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_receipts_previous_sha256",
                table: "receipts",
                column: "previous_sha256",
                unique: true);

            migrationBuilder.AddForeignKey(
                name: "fk_inspections_devices_device_id",
                table: "inspections",
                column: "device_id",
                principalTable: "devices",
                principalColumn: "id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.Sql("""
                CREATE OR REPLACE FUNCTION refuse_evidence_change() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                  IF TG_OP = 'UPDATE' THEN
                    IF TG_TABLE_NAME = 'inspections' THEN
                      IF OLD.status = 'receiving' THEN
                        OLD.status := NEW.status;
                        OLD.submitted_at := NEW.submitted_at;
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

                CREATE TRIGGER evidence_files_evidence BEFORE UPDATE OR DELETE ON evidence_files
                  FOR EACH ROW EXECUTE FUNCTION refuse_evidence_change();
                CREATE TRIGGER devices_evidence BEFORE UPDATE OR DELETE ON devices
                  FOR EACH ROW EXECUTE FUNCTION refuse_evidence_change();
                CREATE TRIGGER receipts_evidence BEFORE UPDATE OR DELETE ON receipts
                  FOR EACH ROW EXECUTE FUNCTION refuse_evidence_change();
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "fk_inspections_devices_device_id",
                table: "inspections");

            migrationBuilder.DropTable(
                name: "devices");

            migrationBuilder.DropTable(
                name: "evidence_files");

            migrationBuilder.DropTable(
                name: "receipts");

            migrationBuilder.DropIndex(
                name: "ix_inspections_device_id",
                table: "inspections");

            migrationBuilder.DropColumn(
                name: "device_id",
                table: "inspections");

            migrationBuilder.DropColumn(
                name: "signature",
                table: "inspections");
        }
    }
}
