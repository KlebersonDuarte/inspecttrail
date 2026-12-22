using System.Net;
using InspectTrail.Api.Access;

namespace InspectTrail.Api.Tests;

public sealed class AssignmentTests(ApiFixture fixture)
{
    [Fact]
    public async Task Technician_sees_only_the_own_open_assignments()
    {
        using var supervisor = await CatalogDriver.ForSupervisorAsync(fixture);
        var ana = await fixture.RegisterAsync(UserRole.Technician);
        var bruno = await fixture.RegisterAsync(UserRole.Technician);
        await CatalogDriver.CreatedIdAsync(supervisor.AssignAsync(await supervisor.EquipmentAsync("Later"), ana.Id,
            CatalogDriver.Today.AddDays(3)));
        await CatalogDriver.CreatedIdAsync(supervisor.AssignAsync(await supervisor.EquipmentAsync("Sooner"), ana.Id));
        await CatalogDriver.CreatedIdAsync(supervisor.AssignAsync(await supervisor.EquipmentAsync("Other"), bruno.Id));
        var cancelled = await CatalogDriver.CreatedIdAsync(
            supervisor.AssignAsync(await supervisor.EquipmentAsync("Cancelled"), ana.Id));
        await CatalogDriver.OkAsync(supervisor.PostAsync($"/assignments/{cancelled}/cancel"));

        using var phone = new CatalogDriver(fixture.ClientFor(ana.FirebaseUid));
        var own = (await phone.ReadAsync("/assignments/mine")).EnumerateArray().ToList();

        Assert.Equal(["Sooner", "Later"], own.Select(a => a.GetProperty("equipmentName").GetString()));
        Assert.All(own, a => Assert.Equal(1, a.GetProperty("itemCount").GetInt32()));
    }

    [Fact]
    public async Task Assignment_moves_to_another_technician_and_day_until_it_is_cancelled()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var ana = await fixture.RegisterAsync(UserRole.Technician);
        var bruno = await fixture.RegisterAsync(UserRole.Technician);
        var id = await CatalogDriver.CreatedIdAsync(api.AssignAsync(await api.EquipmentAsync(), ana.Id));
        var nextWeek = CatalogDriver.Today.AddDays(7);

        var moved = await CatalogDriver.OkAsync(
            api.PatchAsync($"/assignments/{id}", new { technicianId = bruno.Id, dueOn = nextWeek }));
        Assert.Equal(bruno.Id, moved.GetProperty("technicianId").GetGuid());
        Assert.Equal(nextWeek.ToString("yyyy-MM-dd"), moved.GetProperty("dueOn").GetString());

        await CatalogDriver.OkAsync(api.PostAsync($"/assignments/{id}/cancel"));
        using var late = await api.PatchAsync($"/assignments/{id}", new { technicianId = ana.Id });
        using var again = await api.PostAsync($"/assignments/{id}/cancel");
        await ProblemAssert.IsAsync(late, HttpStatusCode.Conflict, "assignment_closed");
        await ProblemAssert.IsAsync(again, HttpStatusCode.Conflict, "assignment_closed");
    }

    [Fact]
    public async Task Repeated_click_creates_one_assignment_and_cancelling_frees_the_equipment()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var technician = await fixture.RegisterAsync(UserRole.Technician);
        var equipment = await api.EquipmentAsync();

        var answers = await Task.WhenAll(Enumerable.Range(0, 5).Select(_ => api.AssignAsync(equipment, technician.Id)));

        var created = Assert.Single(answers, a => a.StatusCode == HttpStatusCode.Created);
        foreach (var refused in answers.Where(a => a != created))
            await ProblemAssert.IsAsync(refused, HttpStatusCode.Conflict, "already_assigned");

        var id = await CatalogDriver.CreatedIdAsync(Task.FromResult(created));
        await CatalogDriver.OkAsync(api.PostAsync($"/assignments/{id}/cancel"));
        await CatalogDriver.CreatedIdAsync(api.AssignAsync(equipment, technician.Id));
    }

    [Fact]
    public async Task Inactive_equipment_and_unpublished_checklist_are_not_assigned()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var technician = await fixture.RegisterAsync(UserRole.Technician);
        var inactive = await api.EquipmentAsync();
        await CatalogDriver.OkAsync(api.PatchAsync($"/equipment/{inactive}", new { active = false }));
        var withoutChecklist = await api.EquipmentAsync(checklist: await api.ChecklistAsync(published: false));

        using var first = await api.AssignAsync(inactive, technician.Id);
        using var second = await api.AssignAsync(withoutChecklist, technician.Id);
        using var third = await api.AssignAsync(Guid.NewGuid(), technician.Id);

        await ProblemAssert.IsAsync(first, HttpStatusCode.Conflict, "equipment_inactive");
        await ProblemAssert.IsAsync(second, HttpStatusCode.Conflict, "checklist_not_published");
        await ProblemAssert.IsAsync(third, HttpStatusCode.NotFound, "not_found");
    }

    [Theory]
    [InlineData(UserRole.Technician, false, 0)]
    [InlineData(UserRole.Supervisor, true, 0)]
    [InlineData(UserRole.Technician, true, -2)]
    public async Task Invalid_person_or_date_is_refused(UserRole role, bool active, int days)
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var person = await fixture.RegisterAsync(role, active);

        using var response = await api.AssignAsync(await api.EquipmentAsync(), person.Id,
            CatalogDriver.Today.AddDays(days));

        await ProblemAssert.IsAsync(response, HttpStatusCode.UnprocessableEntity, "validation_failed");
    }

    [Fact]
    public async Task List_filters_by_status()
    {
        using var api = await CatalogDriver.ForSupervisorAsync(fixture);
        var technician = await fixture.RegisterAsync(UserRole.Technician);
        var id = await CatalogDriver.CreatedIdAsync(api.AssignAsync(await api.EquipmentAsync(), technician.Id));

        Assert.True(await ListsAsync("open"));
        Assert.False(await ListsAsync("cancelled"));
        await CatalogDriver.OkAsync(api.PostAsync($"/assignments/{id}/cancel"));
        Assert.False(await ListsAsync("open"));

        async Task<bool> ListsAsync(string status) => (await api.ReadAsync($"/assignments?status={status}"))
            .EnumerateArray().Any(a => a.GetProperty("id").GetGuid() == id);
    }
}
