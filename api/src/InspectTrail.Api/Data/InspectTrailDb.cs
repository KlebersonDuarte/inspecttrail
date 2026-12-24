using System.Text.Json;
using InspectTrail.Api.Access;
using InspectTrail.Api.Assignments;
using InspectTrail.Api.Catalog;
using InspectTrail.Api.Checklists;
using InspectTrail.Api.Evidence;
using InspectTrail.Api.Inspections;
using InspectTrail.Api.Notifications;
using InspectTrail.Api.Retention;
using InspectTrail.Api.Tickets;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace InspectTrail.Api.Data;

public sealed class InspectTrailDb(DbContextOptions<InspectTrailDb> options) : DbContext(options)
{
    public DbSet<User> Users => Set<User>();
    public DbSet<Site> Sites => Set<Site>();
    public DbSet<Equipment> Equipment => Set<Equipment>();
    public DbSet<Checklist> Checklists => Set<Checklist>();
    public DbSet<Assignment> Assignments => Set<Assignment>();
    public DbSet<Inspection> Inspections => Set<Inspection>();
    public DbSet<Review> Reviews => Set<Review>();
    public DbSet<Device> Devices => Set<Device>();
    public DbSet<Receipt> Receipts => Set<Receipt>();
    public DbSet<FailureTicket> FailureTickets => Set<FailureTicket>();
    public DbSet<NotifiedPhone> NotifiedPhones => Set<NotifiedPhone>();
    public DbSet<Deletion> Deletions => Set<Deletion>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.HasSequence<int>("equipment_code");

        modelBuilder.Entity<User>(user =>
        {
            user.HasIndex(u => u.FirebaseUid).IsUnique();
            user.Property(u => u.FirebaseUid).HasMaxLength(128);
            user.Property(u => u.DisplayName).HasMaxLength(100);
            HasNames(user, u => u.Role, "users", "role");
        });

        modelBuilder.Entity<Site>(site =>
        {
            site.Property(s => s.Id).ValueGeneratedNever();
            site.Property(s => s.Name).HasMaxLength(100);
            site.Property(s => s.Address).HasMaxLength(200);
        });

        modelBuilder.Entity<Equipment>(equipment =>
        {
            equipment.Property(e => e.Id).ValueGeneratedNever();
            equipment.Property(e => e.Code).HasMaxLength(20).ValueGeneratedOnAdd()
                .HasDefaultValueSql("'EQ-' || lpad(nextval('equipment_code')::text, 6, '0')");
            equipment.Property(e => e.Name).HasMaxLength(100);
            equipment.HasIndex(e => e.Code).IsUnique();
            equipment.HasOne<Site>().WithMany().HasForeignKey(e => e.SiteId).OnDelete(DeleteBehavior.Restrict);
            equipment.HasOne<Checklist>().WithMany().HasForeignKey(e => e.ChecklistId)
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<Checklist>(checklist =>
        {
            checklist.Property(c => c.Id).ValueGeneratedNever();
            checklist.Property(c => c.Name).HasMaxLength(100);
            checklist.Ignore(c => c.Draft).Ignore(c => c.NextNumber);
        });

        modelBuilder.Entity<ChecklistVersion>(version =>
        {
            version.ToTable("checklist_versions");
            version.Property(v => v.Id).ValueGeneratedNever();
            version.HasOne<Checklist>().WithMany(c => c.Versions).HasForeignKey(v => v.ChecklistId)
                .OnDelete(DeleteBehavior.Restrict);
            version.HasIndex(v => new { v.ChecklistId, v.Number }).IsUnique();
            version.HasIndex(v => v.ChecklistId, "ix_checklist_versions_one_draft").IsUnique()
                .HasFilter("published_at IS NULL");
        });

        modelBuilder.Entity<ChecklistItem>(item =>
        {
            item.ToTable("checklist_items");
            item.Property(i => i.Id).ValueGeneratedNever();
            item.Property(i => i.Prompt).HasMaxLength(200);
            item.Property(i => i.Unit).HasMaxLength(20);
            item.Property(i => i.Minimum).HasPrecision(12, 3);
            item.Property(i => i.Maximum).HasPrecision(12, 3);
            item.HasOne<ChecklistVersion>().WithMany(v => v.Items).HasForeignKey(i => i.VersionId)
                .OnDelete(DeleteBehavior.Restrict);
            item.HasIndex(i => new { i.VersionId, i.Position }).IsUnique();
            item.HasIndex(i => new { i.VersionId, i.ItemKey }).IsUnique();
            HasNames(item, i => i.Kind, "checklist_items", "kind");
        });

        modelBuilder.Entity<Assignment>(assignment =>
        {
            assignment.Property(a => a.Id).ValueGeneratedNever();
            assignment.HasOne<Equipment>().WithMany().HasForeignKey(a => a.EquipmentId)
                .OnDelete(DeleteBehavior.Restrict);
            assignment.HasOne<User>().WithMany().HasForeignKey(a => a.TechnicianId).OnDelete(DeleteBehavior.Restrict);
            assignment.HasIndex(a => a.EquipmentId, "ix_assignments_one_open").IsUnique()
                .HasFilter("status = 'open' AND correction_of IS NULL");
            assignment.HasOne<Inspection>().WithOne().HasForeignKey<Assignment>(a => a.CorrectionOf)
                .OnDelete(DeleteBehavior.Restrict);
            HasNames(assignment, a => a.Status, "assignments", "status");
        });

        modelBuilder.Entity<Inspection>(inspection =>
        {
            inspection.Property(i => i.Id).ValueGeneratedNever();
            inspection.HasOne<Assignment>().WithMany().HasForeignKey(i => i.AssignmentId)
                .OnDelete(DeleteBehavior.Restrict);
            inspection.HasOne<Inspection>().WithMany().HasForeignKey(i => i.CorrectionOf)
                .OnDelete(DeleteBehavior.Restrict);
            inspection.HasOne<Equipment>().WithMany().HasForeignKey(i => i.EquipmentId)
                .OnDelete(DeleteBehavior.Restrict);
            inspection.HasOne<ChecklistVersion>().WithMany().HasForeignKey(i => i.ChecklistVersionId)
                .OnDelete(DeleteBehavior.Restrict);
            inspection.HasOne<User>().WithMany().HasForeignKey(i => i.TechnicianId).OnDelete(DeleteBehavior.Restrict);
            inspection.HasOne<Device>().WithMany().HasForeignKey(i => i.DeviceId).OnDelete(DeleteBehavior.Restrict);
            inspection.Property(i => i.EquipmentName).HasMaxLength(100);
            inspection.Property(i => i.SiteName).HasMaxLength(100);
            inspection.HasIndex(i => i.SubmittedAt);
            HasNames(inspection, i => i.Status, "inspections", "status");
            HasNames(inspection, i => i.Result, "inspections", "result");
        });

        modelBuilder.Entity<InspectionAnswer>(answer =>
        {
            answer.ToTable("inspection_answers");
            answer.HasKey(a => new { a.InspectionId, a.ItemId });
            answer.Property(a => a.Value).HasMaxLength(500);
            answer.Property(a => a.Note).HasMaxLength(500);
            answer.HasOne<Inspection>().WithMany(i => i.Answers).HasForeignKey(a => a.InspectionId)
                .OnDelete(DeleteBehavior.Restrict);
            answer.HasOne<ChecklistItem>().WithMany().HasForeignKey(a => a.ItemId).OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<InspectionFlag>(flag =>
        {
            flag.HasKey(f => new { f.InspectionId, f.Reason });
            flag.HasOne<Inspection>().WithMany(i => i.Flags).HasForeignKey(f => f.InspectionId)
                .OnDelete(DeleteBehavior.Restrict);
            HasNames(flag, f => f.Reason, "inspection_flags", "reason");
        });

        modelBuilder.Entity<Review>(review =>
        {
            review.HasKey(r => r.InspectionId);
            review.HasOne<Inspection>().WithOne().HasForeignKey<Review>(r => r.InspectionId)
                .OnDelete(DeleteBehavior.Restrict);
            review.HasOne<User>().WithMany().HasForeignKey(r => r.SupervisorId).OnDelete(DeleteBehavior.Restrict);
            review.Property(r => r.Reason).HasMaxLength(500);
            HasNames(review, r => r.Decision, "reviews", "decision");
            review.ToTable("reviews", table => table.HasCheckConstraint(
                "ck_reviews_reason", "(decision = 'returned') = (reason IS NOT NULL)"));
        });

        modelBuilder.Entity<Device>(device =>
        {
            device.Property(d => d.Id).ValueGeneratedNever();
            device.Property(d => d.Model).HasMaxLength(80);
            device.HasOne<User>().WithMany().HasForeignKey(d => d.TechnicianId).OnDelete(DeleteBehavior.Restrict);
            device.HasIndex(d => new { d.TechnicianId, d.KeySha256 }).IsUnique();
        });

        modelBuilder.Entity<EvidenceFile>(file =>
        {
            file.HasKey(f => new { f.InspectionId, f.Id });
            file.Property(f => f.Type).HasMaxLength(20);
            file.HasOne<Inspection>().WithMany(i => i.Files).HasForeignKey(f => f.InspectionId)
                .OnDelete(DeleteBehavior.Restrict);
            file.HasOne<ChecklistItem>().WithMany().HasForeignKey(f => f.ItemId).OnDelete(DeleteBehavior.Restrict);
            HasNames(file, f => f.Kind, "evidence_files", "kind");
        });

        modelBuilder.Entity<Receipt>(receipt =>
        {
            receipt.ToTable("receipts", table => table.HasCheckConstraint("ck_receipts_sequence", "sequence > 0"));
            receipt.HasKey(r => r.Sequence);
            receipt.Property(r => r.Sequence).ValueGeneratedNever();
            receipt.Property(r => r.KeyId).HasMaxLength(64);
            // No foreign key: the receipt outlives its inspection.
            receipt.HasIndex(r => r.InspectionId).IsUnique();
            receipt.HasIndex(r => r.PreviousSha256).IsUnique();
        });

        modelBuilder.Entity<Deletion>(deletion =>
        {
            deletion.HasKey(d => d.InspectionId);
            deletion.Property(d => d.InspectionId).ValueGeneratedNever();
            deletion.HasIndex(d => d.DeletedAt).HasFilter("files_deleted_at IS NULL");
        });

        modelBuilder.Entity<FailureTicket>(ticket =>
        {
            ticket.Property(t => t.Id).ValueGeneratedNever();
            ticket.HasOne<Inspection>().WithMany().HasForeignKey(t => t.InspectionId).OnDelete(DeleteBehavior.Restrict);
            ticket.HasOne<ChecklistItem>().WithMany().HasForeignKey(t => t.ItemId).OnDelete(DeleteBehavior.Restrict);
            ticket.HasOne<Equipment>().WithMany().HasForeignKey(t => t.EquipmentId).OnDelete(DeleteBehavior.Restrict);
            ticket.HasIndex(t => new { t.InspectionId, t.ItemId }).IsUnique();
            ticket.HasIndex(t => new { t.EquipmentId, t.ItemKey, t.CreatedAt });
            ticket.HasIndex(t => t.NextAttemptAt).HasFilter("state = 'waiting'");
            ticket.HasIndex(t => t.Protocol);
            ticket.Property(t => t.Problem).HasMaxLength(40);
            ticket.Property(t => t.Protocol).HasMaxLength(40);
            ticket.Property(t => t.RemoteStatus).HasMaxLength(20);
            ticket.OwnsOne(t => t.Content, content => content.ToJson());
            HasNames(ticket, t => t.State, "failure_tickets", "state");
            ticket.ToTable("failure_tickets", table => table.HasCheckConstraint(
                "ck_failure_tickets_protocol", "(state = 'opened') = (protocol IS NOT NULL)"));
        });

        modelBuilder.Entity<NotifiedPhone>(phone =>
        {
            phone.HasKey(p => p.InstallationId);
            phone.Property(p => p.InstallationId).HasMaxLength(NotificationEndpoints.MaximumId);
            phone.HasOne<User>().WithMany().HasForeignKey(p => p.TechnicianId).OnDelete(DeleteBehavior.Restrict);
        });
    }

    private static void HasNames<TEntity, TEnum>(
        EntityTypeBuilder<TEntity> entity, System.Linq.Expressions.Expression<Func<TEntity, TEnum>> property,
        string table, string column)
        where TEntity : class where TEnum : struct, Enum
    {
        var names = Enum.GetValues<TEnum>().ToDictionary(value => value, Name);
        entity.Property(property).HasMaxLength(20).HasConversion(
            value => Name(value), text => names.Single(pair => pair.Value == text).Key);
        entity.ToTable(table, builder => builder.HasCheckConstraint(
            $"ck_{table}_{column}", $"{column} IN ({string.Join(", ", names.Values.Select(name => $"'{name}'"))})"));
    }

    private static string Name<TEnum>(TEnum value) where TEnum : struct, Enum =>
        JsonNamingPolicy.SnakeCaseLower.ConvertName(value.ToString());
}
