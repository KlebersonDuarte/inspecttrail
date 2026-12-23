using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace InspectTrail.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class OpenTicketsAndNotify : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "failure_tickets",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    inspection_id = table.Column<Guid>(type: "uuid", nullable: false),
                    item_id = table.Column<Guid>(type: "uuid", nullable: false),
                    equipment_id = table.Column<Guid>(type: "uuid", nullable: false),
                    item_key = table.Column<Guid>(type: "uuid", nullable: false),
                    created_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    next_attempt_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    state = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: false),
                    attempts = table.Column<int>(type: "integer", nullable: false),
                    problem = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: true),
                    protocol = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: true),
                    remote_status = table.Column<string>(type: "character varying(20)", maxLength: 20, nullable: true),
                    checked_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true),
                    content = table.Column<string>(type: "jsonb", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_failure_tickets", x => x.id);
                    table.CheckConstraint("ck_failure_tickets_protocol", "(state = 'opened') = (protocol IS NOT NULL)");
                    table.CheckConstraint("ck_failure_tickets_state", "state IN ('waiting', 'opened', 'attention')");
                    table.ForeignKey(
                        name: "fk_failure_tickets_checklist_items_item_id",
                        column: x => x.item_id,
                        principalTable: "checklist_items",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_failure_tickets_equipment_equipment_id",
                        column: x => x.equipment_id,
                        principalTable: "equipment",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "fk_failure_tickets_inspections_inspection_id",
                        column: x => x.inspection_id,
                        principalTable: "inspections",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "notified_phones",
                columns: table => new
                {
                    installation_id = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                    technician_id = table.Column<Guid>(type: "uuid", nullable: false),
                    seen_at = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_notified_phones", x => x.installation_id);
                    table.ForeignKey(
                        name: "fk_notified_phones_users_technician_id",
                        column: x => x.technician_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "ix_failure_tickets_equipment_id_item_key_created_at",
                table: "failure_tickets",
                columns: new[] { "equipment_id", "item_key", "created_at" });

            migrationBuilder.CreateIndex(
                name: "ix_failure_tickets_inspection_id_item_id",
                table: "failure_tickets",
                columns: new[] { "inspection_id", "item_id" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "ix_failure_tickets_item_id",
                table: "failure_tickets",
                column: "item_id");

            migrationBuilder.CreateIndex(
                name: "ix_failure_tickets_next_attempt_at",
                table: "failure_tickets",
                column: "next_attempt_at",
                filter: "state = 'waiting'");

            migrationBuilder.CreateIndex(
                name: "ix_failure_tickets_protocol",
                table: "failure_tickets",
                column: "protocol");

            migrationBuilder.CreateIndex(
                name: "ix_notified_phones_technician_id",
                table: "notified_phones",
                column: "technician_id");

            migrationBuilder.Sql("GRANT DELETE ON notified_phones TO inspecttrail_app;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "failure_tickets");

            migrationBuilder.DropTable(
                name: "notified_phones");
        }
    }
}
