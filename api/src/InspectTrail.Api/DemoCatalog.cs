using InspectTrail.Api.Access;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Catalog;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Data;
using Microsoft.EntityFrameworkCore;

namespace InspectTrail.Api;

public static class DemoCatalog
{
    private sealed record DemoEquipment(string Name, string Checklist, string? Technician = null, int DueInDays = 0);

    private static readonly Dictionary<string, DraftItemInput[]> Checklists = new()
    {
        ["Fire extinguisher"] =
        [
            PassFail("Nothing blocks access to the extinguisher", photo: true),
            Number("Pressure", 10, 14, "bar", critical: true),
            PassFail("Pin and tamper seal are in place", critical: true),
            PassFail("Hose and nozzle have no cracks", photo: true),
            Number("Weight", 8.5m, 9.5m, "kg"),
            Text("Serial number on the cylinder")
        ],
        ["Electrical panel"] =
        [
            PassFail("Door closes and locks", photo: true),
            Number("Hottest point on the thermal camera", null, 60, "°C", critical: true),
            PassFail("Every breaker is identified"),
            PassFail("No exposed conductor", photo: true, critical: true),
            Text("Work done since the last inspection", required: false)
        ],
        ["Lifting hoist"] =
        [
            PassFail("Hook latch closes by itself", photo: true, critical: true),
            Number("Chain wear", null, 5, "%", critical: true),
            PassFail("Emergency stop works", critical: true),
            PassFail("Load limit is readable", photo: true)
        ]
    };

    private static readonly (string Name, string Address, DemoEquipment[] Equipment)[] Sites =
    [
        ("Harbor Warehouse", "12 Quay Street, dock B",
        [
            new("Fire extinguisher, loading dock", "Fire extinguisher", "Ana", -2),
            new("Fire extinguisher, cold room", "Fire extinguisher", "Ana"),
            new("Chain hoist 2 t, bay 3", "Lifting hoist", "Bruno", 1),
            new("Main electrical panel", "Electrical panel", "Davi", 3),
            new("Fire extinguisher, office stairs", "Fire extinguisher")
        ]),
        ("Northside Clinic", "480 Alder Avenue",
        [
            new("Fire extinguisher, reception", "Fire extinguisher", "Ana", 2),
            new("Generator panel, basement", "Electrical panel", "Bruno"),
            new("Fire extinguisher, X-ray room", "Fire extinguisher", "Davi", 1),
            new("Patient hoist, room 12", "Lifting hoist")
        ]),
        ("Mill Road Workshop", "7 Mill Road, rear entrance",
        [
            new("Welding area panel", "Electrical panel", "Davi", 5),
            new("Engine hoist 1 t", "Lifting hoist", "Bruno", 4),
            new("Fire extinguisher, paint booth", "Fire extinguisher"),
            new("Compressor panel", "Electrical panel")
        ])
    ];

    public static async Task CreateAsync(IServiceProvider services)
    {
        await using var scope = services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<InspectTrailDb>();
        if (await db.Sites.AnyAsync()) return;

        await using var transaction = await db.Database.BeginTransactionAsync();
        var checklists = await AddChecklistsAsync(db);
        var technicians = await db.Users.Where(u => u.Role == UserRole.Technician)
            .ToDictionaryAsync(u => u.DisplayName.Split(' ')[0], u => u.Id);
        var today = DateOnly.FromDateTime(DateTime.Now);

        foreach (var (name, address, equipment) in Sites)
        {
            var site = new Site { Id = Guid.CreateVersion7(), Name = name, Address = address };
            db.Sites.Add(site);
            foreach (var demo in equipment)
            {
                var item = new Equipment
                {
                    Id = Guid.CreateVersion7(),
                    Name = demo.Name,
                    SiteId = site.Id,
                    ChecklistId = checklists[demo.Checklist]
                };
                db.Equipment.Add(item);
                await db.SaveChangesAsync();
                if (demo.Technician is null || !technicians.TryGetValue(demo.Technician, out var technician)) continue;
                db.Assignments.Add(new Assignment
                {
                    Id = Guid.CreateVersion7(),
                    EquipmentId = item.Id,
                    TechnicianId = technician,
                    DueOn = today.AddDays(demo.DueInDays)
                });
            }
        }

        await db.SaveChangesAsync();
        await transaction.CommitAsync();
    }

    private static async Task<Dictionary<string, Guid>> AddChecklistsAsync(InspectTrailDb db)
    {
        var ids = new Dictionary<string, Guid>();
        foreach (var (name, items) in Checklists)
        {
            var checklist = new Checklist { Id = Guid.CreateVersion7(), Name = name };
            var version = new ChecklistVersion
            {
                Id = Guid.CreateVersion7(),
                ChecklistId = checklist.Id,
                Number = 1
            };
            db.Add(checklist);
            db.Add(version);
            db.AddRange(items.Select((item, index) => item.ToItem(version.Id, index + 1)));
            await db.SaveChangesAsync();

            version.PublishedAt = DateTimeOffset.UtcNow;
            ids[name] = checklist.Id;
        }

        await db.SaveChangesAsync();
        return ids;
    }

    private static DraftItemInput PassFail(string prompt, bool photo = false, bool critical = false) =>
        new(null, prompt, ItemKind.PassFail, true, null, null, null, photo, critical);

    private static DraftItemInput Number(
        string prompt, decimal? minimum, decimal? maximum, string unit, bool critical = false) =>
        new(null, prompt, ItemKind.Number, true, minimum, maximum, unit, PhotoOnFailure: true, critical);

    private static DraftItemInput Text(string prompt, bool required = true) =>
        new(null, prompt, ItemKind.Text, required, null, null, null, false, false);
}
