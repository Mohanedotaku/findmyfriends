# FindMyFriends Backend API - .NET 8 Minimal API Instructions

## Project Overview

You are building a .NET 8 Minimal API backend for the FindMyFriends mobile application. This API will replace the local SQLite database in the Flutter app with a centralized MySQL database accessible via RESTful endpoints.

## Project Information

- **Project Name**: fiendmyfriends (already created)
- **Framework**: .NET 8 Minimal API
- **Database**: MySQL via WAMP Server
- **ORM**: Entity Framework Core with Pomelo MySQL provider
- **API Style**: RESTful JSON endpoints with Swagger documentation

## Technology Stack

### Required NuGet Packages

```bash
# Entity Framework Core for MySQL
dotnet add package Pomelo.EntityFrameworkCore.MySql --version 8.0.0

# EF Core Design tools for migrations
dotnet add package Microsoft.EntityFrameworkCore.Design --version 8.0.0

# Swagger for API documentation
dotnet add package Swashbuckle.AspNetCore --version 6.5.0

# Optional: For validation
dotnet add package FluentValidation.AspNetCore --version 11.3.0
```

## Database Configuration

### MySQL Connection (WAMP Server)

- **Server**: localhost
- **Port**: 3306 (default)
- **Database**: findmyfriends_db
- **Username**: root
- **Password**: (empty by default, or set your WAMP password)

### Connection String (appsettings.json)

```json
{
  "ConnectionStrings": {
    "DefaultConnection": "Server=localhost;Port=3306;Database=findmyfriends_db;User=root;Password=;AllowPublicKeyRetrieval=True;"
  },
  "Logging": {
    "LogLevel": {
      "Default": "Information",
      "Microsoft.AspNetCore": "Warning"
    }
  },
  "AllowedHosts": "*"
}
```

## Project Structure

Create the following structure in your fiendmyfriends project:

```
fiendmyfriends/
├── Program.cs                          # Main entry point (Minimal API)
├── appsettings.json                    # Configuration
├── appsettings.Development.json        # Development config
├── Models/
│   ├── LocationRequest.cs              # Entity for location requests
│   ├── LocationResponse.cs             # Entity for location responses
│   └── DTOs/
│       ├── CreateLocationRequestDto.cs
│       ├── CreateLocationResponseDto.cs
│       ├── LocationRequestDto.cs
│       └── LocationResponseDto.cs
├── Data/
│   └── AppDbContext.cs                 # EF Core DbContext
└── README.md
```

## Entity Models

### 1. LocationRequest Model (Models/LocationRequest.cs)

```csharp
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace fiendmyfriends.Models;

[Table("location_requests")]
public class LocationRequest
{
    [Key]
    [Column("id")]
    public int Id { get; set; }

    [Required]
    [MaxLength(20)]
    [Column("phone_number")]
    public string PhoneNumber { get; set; } = string.Empty;

    [Column("message")]
    public string? Message { get; set; }

    [Column("timestamp")]
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;

    [Column("is_responded")]
    public bool IsResponded { get; set; } = false;
}
```

### 2. LocationResponse Model (Models/LocationResponse.cs)

```csharp
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace fiendmyfriends.Models;

[Table("location_responses")]
public class LocationResponse
{
    [Key]
    [Column("id")]
    public int Id { get; set; }

    [Required]
    [MaxLength(20)]
    [Column("phone_number")]
    public string PhoneNumber { get; set; } = string.Empty;

    [Required]
    [Column("latitude", TypeName = "decimal(10,8)")]
    public decimal Latitude { get; set; }

    [Required]
    [Column("longitude", TypeName = "decimal(11,8)")]
    public decimal Longitude { get; set; }

    [Column("timestamp")]
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;
}
```

## DTOs (Data Transfer Objects)

### CreateLocationRequestDto.cs

```csharp
using System.ComponentModel.DataAnnotations;

namespace fiendmyfriends.Models.DTOs;

public class CreateLocationRequestDto
{
    [Required(ErrorMessage = "Phone number is required")]
    [Phone(ErrorMessage = "Invalid phone number format")]
    [MaxLength(20)]
    public string PhoneNumber { get; set; } = string.Empty;

    [MaxLength(500)]
    public string? Message { get; set; }
}
```

### CreateLocationResponseDto.cs

```csharp
using System.ComponentModel.DataAnnotations;

namespace fiendmyfriends.Models.DTOs;

public class CreateLocationResponseDto
{
    [Required(ErrorMessage = "Phone number is required")]
    [Phone(ErrorMessage = "Invalid phone number format")]
    [MaxLength(20)]
    public string PhoneNumber { get; set; } = string.Empty;

    [Required(ErrorMessage = "Latitude is required")]
    [Range(-90, 90, ErrorMessage = "Latitude must be between -90 and 90")]
    public decimal Latitude { get; set; }

    [Required(ErrorMessage = "Longitude is required")]
    [Range(-180, 180, ErrorMessage = "Longitude must be between -180 and 180")]
    public decimal Longitude { get; set; }
}
```

### LocationRequestDto.cs

```csharp
namespace fiendmyfriends.Models.DTOs;

public class LocationRequestDto
{
    public int Id { get; set; }
    public string PhoneNumber { get; set; } = string.Empty;
    public string? Message { get; set; }
    public DateTime Timestamp { get; set; }
    public bool IsResponded { get; set; }
}
```

### LocationResponseDto.cs

```csharp
namespace fiendmyfriends.Models.DTOs;

public class LocationResponseDto
{
    public int Id { get; set; }
    public string PhoneNumber { get; set; } = string.Empty;
    public decimal Latitude { get; set; }
    public decimal Longitude { get; set; }
    public DateTime Timestamp { get; set; }
}
```

## DbContext (Data/AppDbContext.cs)

```csharp
using Microsoft.EntityFrameworkCore;
using fiendmyfriends.Models;

namespace fiendmyfriends.Data;

public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options)
    {
    }

    public DbSet<LocationRequest> LocationRequests { get; set; }
    public DbSet<LocationResponse> LocationResponses { get; set; }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        // Configure indexes for better query performance
        modelBuilder.Entity<LocationRequest>()
            .HasIndex(lr => lr.PhoneNumber)
            .HasDatabaseName("idx_requests_phone");

        modelBuilder.Entity<LocationRequest>()
            .HasIndex(lr => lr.Timestamp)
            .HasDatabaseName("idx_requests_timestamp");

        modelBuilder.Entity<LocationResponse>()
            .HasIndex(lr => lr.PhoneNumber)
            .HasDatabaseName("idx_responses_phone");

        modelBuilder.Entity<LocationResponse>()
            .HasIndex(lr => lr.Timestamp)
            .HasDatabaseName("idx_responses_timestamp");
    }
}
```

## Program.cs (Complete Implementation)

```csharp
using Microsoft.EntityFrameworkCore;
using fiendmyfriends.Data;
using fiendmyfriends.Models;
using fiendmyfriends.Models.DTOs;

var builder = WebApplication.CreateBuilder(args);

// Add services to the container
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    c.SwaggerDoc("v1", new() { Title = "FindMyFriends API", Version = "v1" });
});

// Configure MySQL with Pomelo
var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");
builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseMySql(connectionString, ServerVersion.AutoDetect(connectionString)));

// Configure CORS for Flutter app
builder.Services.AddCors(options =>
{
    options.AddPolicy("AllowFlutterApp", policy =>
    {
        policy.AllowAnyOrigin()
              .AllowAnyMethod()
              .AllowAnyHeader();
    });
});

var app = builder.Build();

// Configure the HTTP request pipeline
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseCors("AllowFlutterApp");

// ==================== LOCATION REQUESTS ENDPOINTS ====================

// GET /api/requests - Get all location requests
app.MapGet("/api/requests", async (AppDbContext db, int page = 1, int pageSize = 50) =>
{
    var requests = await db.LocationRequests
        .OrderByDescending(r => r.Timestamp)
        .Skip((page - 1) * pageSize)
        .Take(pageSize)
        .Select(r => new LocationRequestDto
        {
            Id = r.Id,
            PhoneNumber = r.PhoneNumber,
            Message = r.Message,
            Timestamp = r.Timestamp,
            IsResponded = r.IsResponded
        })
        .ToListAsync();

    return Results.Ok(requests);
})
.WithName("GetAllRequests")
.WithOpenApi();

// GET /api/requests/pending - Get pending (unresponded) location requests
app.MapGet("/api/requests/pending", async (AppDbContext db) =>
{
    var requests = await db.LocationRequests
        .Where(r => !r.IsResponded)
        .OrderByDescending(r => r.Timestamp)
        .Select(r => new LocationRequestDto
        {
            Id = r.Id,
            PhoneNumber = r.PhoneNumber,
            Message = r.Message,
            Timestamp = r.Timestamp,
            IsResponded = r.IsResponded
        })
        .ToListAsync();

    return Results.Ok(requests);
})
.WithName("GetPendingRequests")
.WithOpenApi();

// GET /api/requests/{id} - Get request by ID
app.MapGet("/api/requests/{id:int}", async (int id, AppDbContext db) =>
{
    var request = await db.LocationRequests.FindAsync(id);

    if (request == null)
        return Results.NotFound(new { error = "Request not found" });

    var dto = new LocationRequestDto
    {
        Id = request.Id,
        PhoneNumber = request.PhoneNumber,
        Message = request.Message,
        Timestamp = request.Timestamp,
        IsResponded = request.IsResponded
    };

    return Results.Ok(dto);
})
.WithName("GetRequestById")
.WithOpenApi();

// GET /api/requests/phone/{phoneNumber} - Get requests by phone number
app.MapGet("/api/requests/phone/{phoneNumber}", async (string phoneNumber, AppDbContext db) =>
{
    var requests = await db.LocationRequests
        .Where(r => r.PhoneNumber == phoneNumber)
        .OrderByDescending(r => r.Timestamp)
        .Select(r => new LocationRequestDto
        {
            Id = r.Id,
            PhoneNumber = r.PhoneNumber,
            Message = r.Message,
            Timestamp = r.Timestamp,
            IsResponded = r.IsResponded
        })
        .ToListAsync();

    return Results.Ok(requests);
})
.WithName("GetRequestsByPhone")
.WithOpenApi();

// POST /api/requests - Create new location request
app.MapPost("/api/requests", async (CreateLocationRequestDto dto, AppDbContext db) =>
{
    var request = new LocationRequest
    {
        PhoneNumber = dto.PhoneNumber,
        Message = dto.Message ?? "please send me your location",
        Timestamp = DateTime.UtcNow,
        IsResponded = false
    };

    db.LocationRequests.Add(request);
    await db.SaveChangesAsync();

    var responseDto = new LocationRequestDto
    {
        Id = request.Id,
        PhoneNumber = request.PhoneNumber,
        Message = request.Message,
        Timestamp = request.Timestamp,
        IsResponded = request.IsResponded
    };

    return Results.Created($"/api/requests/{request.Id}", responseDto);
})
.WithName("CreateRequest")
.WithOpenApi();

// PUT /api/requests/{id}/respond - Mark request as responded
app.MapPut("/api/requests/{id:int}/respond", async (int id, AppDbContext db) =>
{
    var request = await db.LocationRequests.FindAsync(id);

    if (request == null)
        return Results.NotFound(new { error = "Request not found" });

    request.IsResponded = true;
    await db.SaveChangesAsync();

    return Results.NoContent();
})
.WithName("MarkRequestResponded")
.WithOpenApi();

// DELETE /api/requests/{id} - Delete request
app.MapDelete("/api/requests/{id:int}", async (int id, AppDbContext db) =>
{
    var request = await db.LocationRequests.FindAsync(id);

    if (request == null)
        return Results.NotFound(new { error = "Request not found" });

    db.LocationRequests.Remove(request);
    await db.SaveChangesAsync();

    return Results.NoContent();
})
.WithName("DeleteRequest")
.WithOpenApi();

// ==================== LOCATION RESPONSES ENDPOINTS ====================

// GET /api/responses - Get all location responses
app.MapGet("/api/responses", async (AppDbContext db, int page = 1, int pageSize = 50) =>
{
    var responses = await db.LocationResponses
        .OrderByDescending(r => r.Timestamp)
        .Skip((page - 1) * pageSize)
        .Take(pageSize)
        .Select(r => new LocationResponseDto
        {
            Id = r.Id,
            PhoneNumber = r.PhoneNumber,
            Latitude = r.Latitude,
            Longitude = r.Longitude,
            Timestamp = r.Timestamp
        })
        .ToListAsync();

    return Results.Ok(responses);
})
.WithName("GetAllResponses")
.WithOpenApi();

// GET /api/responses/{id} - Get response by ID
app.MapGet("/api/responses/{id:int}", async (int id, AppDbContext db) =>
{
    var response = await db.LocationResponses.FindAsync(id);

    if (response == null)
        return Results.NotFound(new { error = "Response not found" });

    var dto = new LocationResponseDto
    {
        Id = response.Id,
        PhoneNumber = response.PhoneNumber,
        Latitude = response.Latitude,
        Longitude = response.Longitude,
        Timestamp = response.Timestamp
    };

    return Results.Ok(dto);
})
.WithName("GetResponseById")
.WithOpenApi();

// GET /api/responses/phone/{phoneNumber} - Get responses by phone number
app.MapGet("/api/responses/phone/{phoneNumber}", async (string phoneNumber, AppDbContext db) =>
{
    var responses = await db.LocationResponses
        .Where(r => r.PhoneNumber == phoneNumber)
        .OrderByDescending(r => r.Timestamp)
        .Select(r => new LocationResponseDto
        {
            Id = r.Id,
            PhoneNumber = r.PhoneNumber,
            Latitude = r.Latitude,
            Longitude = r.Longitude,
            Timestamp = r.Timestamp
        })
        .ToListAsync();

    return Results.Ok(responses);
})
.WithName("GetResponsesByPhone")
.WithOpenApi();

// POST /api/responses - Create new location response
app.MapPost("/api/responses", async (CreateLocationResponseDto dto, AppDbContext db) =>
{
    var response = new LocationResponse
    {
        PhoneNumber = dto.PhoneNumber,
        Latitude = dto.Latitude,
        Longitude = dto.Longitude,
        Timestamp = DateTime.UtcNow
    };

    db.LocationResponses.Add(response);
    await db.SaveChangesAsync();

    var responseDto = new LocationResponseDto
    {
        Id = response.Id,
        PhoneNumber = response.PhoneNumber,
        Latitude = response.Latitude,
        Longitude = response.Longitude,
        Timestamp = response.Timestamp
    };

    return Results.Created($"/api/responses/{response.Id}", responseDto);
})
.WithName("CreateResponse")
.WithOpenApi();

// DELETE /api/responses/{id} - Delete response
app.MapDelete("/api/responses/{id:int}", async (int id, AppDbContext db) =>
{
    var response = await db.LocationResponses.FindAsync(id);

    if (response == null)
        return Results.NotFound(new { error = "Response not found" });

    db.LocationResponses.Remove(response);
    await db.SaveChangesAsync();

    return Results.NoContent();
})
.WithName("DeleteResponse")
.WithOpenApi();

// ==================== UTILITY ENDPOINTS ====================

// GET /api/health - Health check
app.MapGet("/api/health", () => Results.Ok(new { status = "healthy", timestamp = DateTime.UtcNow }))
    .WithName("HealthCheck")
    .WithOpenApi();

// GET /api/stats - Get statistics
app.MapGet("/api/stats", async (AppDbContext db) =>
{
    var stats = new
    {
        totalRequests = await db.LocationRequests.CountAsync(),
        pendingRequests = await db.LocationRequests.CountAsync(r => !r.IsResponded),
        respondedRequests = await db.LocationRequests.CountAsync(r => r.IsResponded),
        totalResponses = await db.LocationResponses.CountAsync()
    };

    return Results.Ok(stats);
})
.WithName("GetStats")
.WithOpenApi();

app.Run();
```

## Setup Instructions

### Step 1: Install Required Packages

```bash
cd C:\Ing-3\Mobile\T\findmyfriends\fiendmyfriends

# Install NuGet packages
dotnet add package Pomelo.EntityFrameworkCore.MySql --version 8.0.0
dotnet add package Microsoft.EntityFrameworkCore.Design --version 8.0.0
dotnet add package Swashbuckle.AspNetCore --version 6.5.0

# Restore packages
dotnet restore
```

### Step 2: Create Database Structure

Create all the files mentioned above (Models, DTOs, DbContext, Program.cs) with the provided code.

### Step 3: Update appsettings.json

```json
{
  "ConnectionStrings": {
    "DefaultConnection": "Server=localhost;Port=3306;Database=findmyfriends_db;User=root;Password=;AllowPublicKeyRetrieval=True;"
  },
  "Logging": {
    "LogLevel": {
      "Default": "Information",
      "Microsoft.AspNetCore": "Warning"
    }
  },
  "AllowedHosts": "*"
}
```

### Step 4: Create and Apply Migrations

```bash
# Create initial migration
dotnet ef migrations add InitialCreate

# Apply migration to create database
dotnet ef database update
```

### Step 5: Run the API

```bash
# Development mode
dotnet run

# Or with watch mode (auto-restart on changes)
dotnet watch run
```

The API will be available at:

- HTTP: http://localhost:5000
- HTTPS: https://localhost:5001
- Swagger UI: http://localhost:5000/swagger

## Testing the API

### Using Swagger UI

1. Navigate to http://localhost:5000/swagger
2. Expand any endpoint
3. Click "Try it out"
4. Fill in the parameters
5. Click "Execute"

### Using curl

```bash
# Create a location request
curl -X POST http://localhost:5000/api/requests \
  -H "Content-Type: application/json" \
  -d "{\"phoneNumber\":\"+1234567890\",\"message\":\"please send me your location\"}"

# Get all requests
curl http://localhost:5000/api/requests

# Create a location response
curl -X POST http://localhost:5000/api/responses \
  -H "Content-Type: application/json" \
  -d "{\"phoneNumber\":\"+1234567890\",\"latitude\":35.6762,\"longitude\":139.6503}"

# Get all responses
curl http://localhost:5000/api/responses
```

## API Endpoints Summary

### Location Requests

- `GET /api/requests` - Get all requests (paginated)
- `GET /api/requests/pending` - Get pending requests only
- `GET /api/requests/{id}` - Get request by ID
- `GET /api/requests/phone/{phoneNumber}` - Get requests by phone
- `POST /api/requests` - Create new request
- `PUT /api/requests/{id}/respond` - Mark as responded
- `DELETE /api/requests/{id}` - Delete request

### Location Responses

- `GET /api/responses` - Get all responses (paginated)
- `GET /api/responses/{id}` - Get response by ID
- `GET /api/responses/phone/{phoneNumber}` - Get responses by phone
- `POST /api/responses` - Create new response
- `DELETE /api/responses/{id}` - Delete response

### Utility

- `GET /api/health` - Health check
- `GET /api/stats` - Get statistics

## Important Notes

1. **WAMP Server Must Be Running**: Ensure MySQL service is started in WAMP before running the API
2. **Port Configuration**: Default port is 5000 (HTTP) and 5001 (HTTPS)
3. **CORS**: Already configured to allow all origins for Flutter app development
4. **Database Creation**: EF Core will automatically create the database when you run migrations
5. **UTC Times**: All timestamps are stored in UTC
6. **Pagination**: List endpoints support pagination with `page` and `pageSize` query parameters

## Troubleshooting

### "Unable to connect to any of the specified MySQL hosts"

- Check WAMP Server is running (green icon)
- Verify MySQL service is started
- Check connection string in appsettings.json

### "Database does not exist"

- Run `dotnet ef database update` to create the database

### "Migration failed"

- Delete Migrations folder
- Run `dotnet ef migrations add InitialCreate` again
- Run `dotnet ef database update`

### Port already in use

- Change port in Properties/launchSettings.json
- Or stop other services using port 5000

## Next Steps

After the API is running:

1. Test all endpoints using Swagger
2. Verify database tables are created in phpMyAdmin
3. Note the API URL for Flutter app configuration
4. Update Flutter app to use this API instead of SQLite
