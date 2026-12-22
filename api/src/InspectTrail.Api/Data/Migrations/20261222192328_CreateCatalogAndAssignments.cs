using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace InspectTrail.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class CreateCatalogAndAssignments : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateSequence<int>(
                name: "equipment_code");

            migrationBuilder.CreateTable(
                name: "checklists",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_checklists", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "sites",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    address = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_sites", x => x.id);
                });

            migrationBuilder.CreateTable(
                name: "checklist_versions",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    checklist_id = table.Column<Guid>(type: "uuid", nullable: false),
                    number = table.Column<int>(type: "integer", nullable: false),
                    published_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_checklist_versions", x => x.id);
                    table.ForeignKey(
                        name: "fk_checklist_versions_checklists_checklist_id",
                        column: x => x.checklist_id,
                        principalTable: "checklists",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "equipment",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    code = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false, defaultValueSql: "'EQ-' || lpad(nextval('equipment_code')::text, 6, '0')"),
                    name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    site_id = table.Column<Guid>(type: "uuid", nullable: false),
                    checklist_id = table.Column<Guid>(type: "uuid", nullable: false),
                    active = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_equipment", x => x.id);
                    table.ForeignKey(
                        name: "fk_equipment_checklists_checklist_id",
                        column: x => x.checklist_id,
                        principalTable: "checklists",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_equipment_sites_site_id",
                        column: x => x.site_id,
                        principalTable: "sites",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "checklist_items",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    version_id = table.Column<Guid>(type: "uuid", nullable: false),
                    item_key = table.Column<Guid>(type: "uuid", nullable: false),
                    position = table.Column<int>(type: "integer", nullable: false),
                    prompt = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    kind = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    required = table.Column<bool>(type: "boolean", nullable: false),
                    minimum = table.Column<decimal>(type: "numeric(12,3)", precision: 12, scale: 3, nullable: true),
                    maximum = table.Column<decimal>(type: "numeric(12,3)", precision: 12, scale: 3, nullable: true),
                    unit = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: true),
                    photo_on_failure = table.Column<bool>(type: "boolean", nullable: false),
                    critical = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_checklist_items", x => x.id);
                    table.CheckConstraint("ck_checklist_items_kind", "kind IN ('pass_fail', 'number', 'text')");
                    table.ForeignKey(
                        name: "fk_checklist_items_checklist_versions_version_id",
                        column: x => x.version_id,
                        principalTable: "checklist_versions",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "assignments",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    equipment_id = table.Column<Guid>(type: "uuid", nullable: false),
                    technician_id = table.Column<Guid>(type: "uuid", nullable: false),
                    due_on = table.Column<DateOnly>(type: "date", nullable: false),
                    status = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_assignments", x => x.id);
                    table.CheckConstraint("ck_assignments_status", "status IN ('open', 'completed', 'cancelled')");
                    table.ForeignKey(
                        name: "fk_assignments_equipment_equipment_id",
                        column: x => x.equipment_id,
                        principalTable: "equipment",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_assignments_users_technician_id",
                        column: x => x.technician_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "ix_assignments_equipment_id",
                table: "assignments",
                column: "equipment_id",
                unique: true,
                filter: "status = 'open'");

            migrationBuilder.CreateIndex(
                name: "ix_assignments_technician_id",
                table: "assignments",
                column: "technician_id");

            migrationBuilder.CreateIndex(
                name: "ix_checklist_items_version_id_item_key",
                table: "checklist_items",
                columns: new[] { "version_id", "item_key" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_checklist_items_version_id_position",
                table: "checklist_items",
                columns: new[] { "version_id", "position" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_checklist_versions_checklist_id",
                table: "checklist_versions",
                column: "checklist_id",
                unique: true,
                filter: "published_at IS NULL");

            migrationBuilder.CreateIndex(
                name: "ix_checklist_versions_checklist_id_number",
                table: "checklist_versions",
                columns: new[] { "checklist_id", "number" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_equipment_checklist_id",
                table: "equipment",
                column: "checklist_id");

            migrationBuilder.CreateIndex(
                name: "ix_equipment_code",
                table: "equipment",
                column: "code",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_equipment_site_id",
                table: "equipment",
                column: "site_id");

            migrationBuilder.Sql("""
                CREATE FUNCTION refuse_published_version() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                  IF OLD.published_at IS NOT NULL THEN
                    RAISE EXCEPTION 'A published checklist version cannot change.' USING ERRCODE = 'restrict_violation';
                  END IF;
                  RETURN COALESCE(NEW, OLD);
                END $$;

                CREATE TRIGGER checklist_versions_published BEFORE UPDATE OR DELETE ON checklist_versions
                  FOR EACH ROW EXECUTE FUNCTION refuse_published_version();

                CREATE FUNCTION refuse_published_item() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                  PERFORM 1 FROM checklist_versions
                    WHERE id IN (OLD.version_id, NEW.version_id) AND published_at IS NOT NULL;
                  IF FOUND THEN
                    RAISE EXCEPTION 'The items of a published checklist version cannot change.'
                      USING ERRCODE = 'restrict_violation';
                  END IF;
                  RETURN COALESCE(NEW, OLD);
                END $$;

                CREATE TRIGGER checklist_items_published BEFORE INSERT OR UPDATE OR DELETE ON checklist_items
                  FOR EACH ROW EXECUTE FUNCTION refuse_published_item();

                GRANT DELETE ON checklist_items TO inspecttrail_app;
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "assignments");

            migrationBuilder.DropTable(
                name: "checklist_items");

            migrationBuilder.DropTable(
                name: "equipment");

            migrationBuilder.DropTable(
                name: "checklist_versions");

            migrationBuilder.DropTable(
                name: "sites");

            migrationBuilder.DropTable(
                name: "checklists");

            migrationBuilder.DropSequence(
                name: "equipment_code");

            migrationBuilder.Sql("DROP FUNCTION refuse_published_version(); DROP FUNCTION refuse_published_item();");
        }
    }
}
