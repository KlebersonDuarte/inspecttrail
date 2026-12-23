using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using Npgsql;

namespace InspectTrail.Api.Tests;

public sealed class MigrationTests(ApiFixture fixture)
{
    private const string Catalog = """
        INSERT INTO users (id, firebase_uid, display_name, role, active)
          VALUES ('00000000-0000-0000-0000-000000000001', 'uid', 'Ana', 'technician', true);
        INSERT INTO sites (id, name, address) VALUES ('00000000-0000-0000-0000-000000000002', 'Harbor', 'Quay');
        INSERT INTO checklists (id, name) VALUES ('00000000-0000-0000-0000-000000000003', 'Extinguisher');
        INSERT INTO checklist_versions (id, checklist_id, number, published_at)
          VALUES ('00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000003', 1, now());
        INSERT INTO equipment (id, name, site_id, checklist_id, active)
          VALUES ('00000000-0000-0000-0000-000000000005', 'New name', '00000000-0000-0000-0000-000000000002',
                  '00000000-0000-0000-0000-000000000003', true);
        """;

    private static CancellationToken Cancellation => TestContext.Current.CancellationToken;

    [Fact]
    public async Task Inspection_received_before_keeps_its_name_and_gets_the_site()
    {
        await using var db = await CreateAsync("SealEvidence");
        await db.Database.ExecuteSqlRawAsync(Catalog + """
            INSERT INTO devices (id, technician_id, public_key, key_sha256, model, registered_at)
              VALUES ('00000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-000000000001', 'x', 'x', 'Pixel', now());
            INSERT INTO inspections (id, equipment_id, checklist_version_id, technician_id, document, document_sha256,
                                     device_id, signature, result, started_at, finished_at, received_at, status, submitted_at)
              VALUES ('00000000-0000-0000-0000-000000000007', '00000000-0000-0000-0000-000000000005',
                      '00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000001',
                      '{{"equipment":{{"name":"Old name"}}}}', 'x', '00000000-0000-0000-0000-000000000006', 'x', 'passed',
                      now(), now(), now(), 'submitted', now());
            """, Cancellation);

        await db.Database.MigrateAsync(Cancellation);

        var kept = await db.Inspections.Select(i => new { i.EquipmentName, i.SiteName }).SingleAsync(Cancellation);
        Assert.Equal(("Old name", "Harbor"), (kept.EquipmentName, kept.SiteName));
        await Assert.ThrowsAsync<PostgresException>(() => db.Database.ExecuteSqlRawAsync(
            "UPDATE inspections SET site_name = 'x'", Cancellation));
    }

    [Fact]
    public async Task Inspection_without_a_seal_stops_the_update_with_a_reason()
    {
        await using var db = await CreateAsync("ReceiveInspections");
        await db.Database.ExecuteSqlRawAsync(Catalog + """
            INSERT INTO inspections (id, equipment_id, checklist_version_id, technician_id, document, document_sha256,
                                     result, started_at, finished_at, received_at, status, submitted_at)
              VALUES ('00000000-0000-0000-0000-000000000007', '00000000-0000-0000-0000-000000000005',
                      '00000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000001', 'x', 'x', 'passed',
                      now(), now(), now(), 'submitted', now());
            """, Cancellation);

        var refused = await Assert.ThrowsAsync<PostgresException>(() => db.Database.MigrateAsync(Cancellation));

        Assert.Contains("have no seal", refused.MessageText);
    }

    private async Task<InspectTrailDb> CreateAsync(string lastMigration)
    {
        var options = new DbContextOptionsBuilder<InspectTrailDb>();
        options.UseInspectTrail(await fixture.CreateDatabaseAsync());
        var db = new InspectTrailDb(options.Options);
        await db.GetService<IMigrator>().MigrateAsync(lastMigration, Cancellation);
        return db;
    }
}
