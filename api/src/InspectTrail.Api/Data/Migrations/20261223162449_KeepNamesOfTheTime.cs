using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace InspectTrail.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class KeepNamesOfTheTime : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Earlier documents have no site, so theirs is the one registered today.
            migrationBuilder.Sql("""
                ALTER TABLE inspections
                  ADD COLUMN equipment_name character varying(100),
                  ADD COLUMN site_name character varying(100);
                ALTER TABLE inspections DISABLE TRIGGER inspections_evidence;
                UPDATE inspections SET
                  equipment_name = convert_from(document, 'UTF8')::jsonb -> 'equipment' ->> 'name',
                  site_name = (SELECT sites.name FROM equipment JOIN sites ON sites.id = equipment.site_id
                               WHERE equipment.id = inspections.equipment_id);
                ALTER TABLE inspections ENABLE TRIGGER inspections_evidence;
                ALTER TABLE inspections
                  ALTER COLUMN equipment_name SET NOT NULL,
                  ALTER COLUMN site_name SET NOT NULL;
                """);

            migrationBuilder.AddCheckConstraint(
                name: "ck_receipts_sequence",
                table: "receipts",
                sql: "sequence > 0");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "ck_receipts_sequence",
                table: "receipts");

            migrationBuilder.DropColumn(
                name: "equipment_name",
                table: "inspections");

            migrationBuilder.DropColumn(
                name: "site_name",
                table: "inspections");
        }
    }
}
