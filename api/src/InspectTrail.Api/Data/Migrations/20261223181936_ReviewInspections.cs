using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace InspectTrail.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class ReviewInspections : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "ix_assignments_equipment_id",
                table: "assignments");

            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "abandoned_at",
                table: "inspections",
                type: "timestamp with time zone",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "correction_of",
                table: "inspections",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "correction_of",
                table: "assignments",
                type: "uuid",
                nullable: true);

            migrationBuilder.CreateTable(
                name: "reviews",
                columns: table => new
                {
                    inspection_id = table.Column<Guid>(type: "uuid", nullable: false),
                    supervisor_id = table.Column<Guid>(type: "uuid", nullable: false),
                    decision = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    reason = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    decided_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_reviews", x => x.inspection_id);
                    table.CheckConstraint("ck_reviews_decision", "decision IN ('approved', 'returned')");
                    table.CheckConstraint("ck_reviews_reason", "(decision = 'returned') = (reason IS NOT NULL)");
                    table.ForeignKey(
                        name: "fk_reviews_inspections_inspection_id",
                        column: x => x.inspection_id,
                        principalTable: "inspections",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_reviews_users_supervisor_id",
                        column: x => x.supervisor_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "ix_inspections_correction_of",
                table: "inspections",
                column: "correction_of");

            migrationBuilder.CreateIndex(
                name: "ix_assignments_correction_of",
                table: "assignments",
                column: "correction_of",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_assignments_equipment_id",
                table: "assignments",
                column: "equipment_id",
                unique: true,
                filter: "status = 'open' AND correction_of IS NULL");

            migrationBuilder.CreateIndex(
                name: "ix_reviews_supervisor_id",
                table: "reviews",
                column: "supervisor_id");

            migrationBuilder.AddForeignKey(
                name: "fk_assignments_inspections_correction_of",
                table: "assignments",
                column: "correction_of",
                principalTable: "inspections",
                principalColumn: "id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "fk_inspections_inspections_correction_of",
                table: "inspections",
                column: "correction_of",
                principalTable: "inspections",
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

                CREATE TRIGGER reviews_evidence BEFORE UPDATE OR DELETE ON reviews
                  FOR EACH ROW EXECUTE FUNCTION refuse_evidence_change();
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "fk_assignments_inspections_correction_of",
                table: "assignments");

            migrationBuilder.DropForeignKey(
                name: "fk_inspections_inspections_correction_of",
                table: "inspections");

            migrationBuilder.DropTable(
                name: "reviews");

            migrationBuilder.DropIndex(
                name: "ix_inspections_correction_of",
                table: "inspections");

            migrationBuilder.DropIndex(
                name: "ix_assignments_correction_of",
                table: "assignments");

            migrationBuilder.DropIndex(
                name: "ix_assignments_equipment_id",
                table: "assignments");

            migrationBuilder.DropColumn(
                name: "abandoned_at",
                table: "inspections");

            migrationBuilder.DropColumn(
                name: "correction_of",
                table: "inspections");

            migrationBuilder.DropColumn(
                name: "correction_of",
                table: "assignments");

            migrationBuilder.CreateIndex(
                name: "ix_assignments_equipment_id",
                table: "assignments",
                column: "equipment_id",
                unique: true,
                filter: "status = 'open'");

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
                """);
        }
    }
}
