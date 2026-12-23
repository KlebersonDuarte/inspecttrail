using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace InspectTrail.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class ReceiveInspections : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "inspections",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    assignment_id = table.Column<Guid>(type: "uuid", nullable: true),
                    equipment_id = table.Column<Guid>(type: "uuid", nullable: false),
                    checklist_version_id = table.Column<Guid>(type: "uuid", nullable: false),
                    technician_id = table.Column<Guid>(type: "uuid", nullable: false),
                    document = table.Column<byte[]>(type: "bytea", nullable: false),
                    document_sha256 = table.Column<byte[]>(type: "bytea", nullable: false),
                    result = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    started_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    finished_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    received_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    status = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    submitted_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_inspections", x => x.id);
                    table.CheckConstraint("ck_inspections_result", "result IN ('passed', 'failed')");
                    table.CheckConstraint("ck_inspections_status", "status IN ('receiving', 'submitted')");
                    table.ForeignKey(
                        name: "fk_inspections_assignments_assignment_id",
                        column: x => x.assignment_id,
                        principalTable: "assignments",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_inspections_checklist_versions_checklist_version_id",
                        column: x => x.checklist_version_id,
                        principalTable: "checklist_versions",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_inspections_equipment_equipment_id",
                        column: x => x.equipment_id,
                        principalTable: "equipment",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_inspections_users_technician_id",
                        column: x => x.technician_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "inspection_answers",
                columns: table => new
                {
                    inspection_id = table.Column<Guid>(type: "uuid", nullable: false),
                    item_id = table.Column<Guid>(type: "uuid", nullable: false),
                    value = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    not_applicable = table.Column<bool>(type: "boolean", nullable: false),
                    note = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: false),
                    failed = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_inspection_answers", x => new { x.inspection_id, x.item_id });
                    table.ForeignKey(
                        name: "fk_inspection_answers_checklist_items_item_id",
                        column: x => x.item_id,
                        principalTable: "checklist_items",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_inspection_answers_inspections_inspection_id",
                        column: x => x.inspection_id,
                        principalTable: "inspections",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "inspection_flags",
                columns: table => new
                {
                    inspection_id = table.Column<Guid>(type: "uuid", nullable: false),
                    reason = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_inspection_flags", x => new { x.inspection_id, x.reason });
                    table.CheckConstraint("ck_inspection_flags_reason", "reason IN ('duplicate_assignment', 'cancelled_assignment', 'reassigned', 'outdated_checklist', 'inactive_equipment', 'phone_clock_ahead', 'phone_clock_changed')");
                    table.ForeignKey(
                        name: "fk_inspection_flags_inspections_inspection_id",
                        column: x => x.inspection_id,
                        principalTable: "inspections",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "ix_inspection_answers_item_id",
                table: "inspection_answers",
                column: "item_id");

            migrationBuilder.CreateIndex(
                name: "ix_inspections_assignment_id",
                table: "inspections",
                column: "assignment_id");

            migrationBuilder.CreateIndex(
                name: "ix_inspections_checklist_version_id",
                table: "inspections",
                column: "checklist_version_id");

            migrationBuilder.CreateIndex(
                name: "ix_inspections_equipment_id",
                table: "inspections",
                column: "equipment_id");

            migrationBuilder.CreateIndex(
                name: "ix_inspections_submitted_at",
                table: "inspections",
                column: "submitted_at");

            migrationBuilder.CreateIndex(
                name: "ix_inspections_technician_id",
                table: "inspections",
                column: "technician_id");

            migrationBuilder.Sql("""
                CREATE FUNCTION refuse_evidence_change() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                  IF TG_OP = 'UPDATE' AND TG_TABLE_NAME = 'inspections' THEN
                    IF OLD.status = 'receiving' THEN
                      OLD.status := NEW.status;
                      OLD.submitted_at := NEW.submitted_at;
                      IF OLD IS NOT DISTINCT FROM NEW THEN
                        RETURN NEW;
                      END IF;
                    END IF;
                  END IF;
                  RAISE EXCEPTION 'A received inspection cannot change.' USING ERRCODE = 'restrict_violation';
                END $$;

                CREATE TRIGGER inspections_evidence BEFORE UPDATE OR DELETE ON inspections
                  FOR EACH ROW EXECUTE FUNCTION refuse_evidence_change();
                CREATE TRIGGER inspection_answers_evidence BEFORE UPDATE OR DELETE ON inspection_answers
                  FOR EACH ROW EXECUTE FUNCTION refuse_evidence_change();
                CREATE TRIGGER inspection_flags_evidence BEFORE UPDATE OR DELETE ON inspection_flags
                  FOR EACH ROW EXECUTE FUNCTION refuse_evidence_change();
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "inspection_answers");

            migrationBuilder.DropTable(
                name: "inspection_flags");

            migrationBuilder.DropTable(
                name: "inspections");

            migrationBuilder.Sql("DROP FUNCTION refuse_evidence_change();");
        }
    }
}
