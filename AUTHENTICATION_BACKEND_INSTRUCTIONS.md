# Authentication Backend Implementation - .NET 8 Minimal API

## Overview

This guide adds JWT-based authentication to the FindMyFriends .NET 8 API, allowing users to register, login, and access their own location data securely.

## Architecture Changes

### User Authentication Flow

1. **Register**: User creates account with username/password → Returns JWT token
2. **Login**: User authenticates → Returns JWT token
3. **Protected Endpoints**: All location requests/responses now require valid JWT token
4. **Data Isolation**: Each user can only see their own location requests/responses

### Database Schema Updates

- Add `Users` table with username, password hash, email
- Add `UserId` foreign key to `LocationRequests` and `LocationResponses` tables
- Implement proper relationships and cascading deletes

## Step 1: Install Required NuGet Packages

```powershell
cd "path\to\fiendmyfriends"

# Authentication & JWT
dotnet add package Microsoft.AspNetCore.Authentication.JwtBearer --version 8.0.0
dotnet add package System.IdentityModel.Tokens.Jwt --version 7.0.0

# Password Hashing
dotnet add package BCrypt.Net-Next --version 4.0.3

# Existing packages (if not already installed)
dotnet add package Pomelo.EntityFrameworkCore.MySql --version 8.0.0
dotnet add package Microsoft.EntityFrameworkCore.Design --version 8.0.0
dotnet add package Swashbuckle.AspNetCore --version 6.5.0
```

## Step 2: Update Project Structure

```
fiendmyfriends/
├── Program.cs (UPDATE)
├── appsettings.json (UPDATE)
├── Models/
│   ├── User.cs (NEW)
│   ├── LocationRequest.cs (UPDATE - add UserId)
│   ├── LocationResponse.cs (UPDATE - add UserId)
│   └── DTOs/
│       ├── RegisterDto.cs (NEW)
│       ├── LoginDto.cs (NEW)
│       ├── AuthResponseDto.cs (NEW)
│       ├── CreateLocationRequestDto.cs (UPDATE)
│       ├── LocationRequestResponseDto.cs (KEEP)
│       ├── CreateLocationResponseDto.cs (UPDATE)
│       └── LocationResponseResponseDto.cs (KEEP)
├── Data/
│   └── AppDbContext.cs (UPDATE)
└── Services/
    ├── IAuthService.cs (NEW)
    └── AuthService.cs (NEW)
```

## Step 3: Create User Model

**File: `Models/User.cs`**

```csharp
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace fiendmyfriends.Models;

[Table("users")]
public class User
{
    [Key]
    [Column("id")]
    public int Id { get; set; }

    [Required]
    [MaxLength(50)]
    [Column("username")]
    public string Username { get; set; } = string.Empty;

    [Required]
    [MaxLength(255)]
    [Column("password_hash")]
    public string PasswordHash { get; set; } = string.Empty;

    [Required]
    [MaxLength(100)]
    [Column("email")]
    public string Email { get; set; } = string.Empty;

    [Column("created_at")]
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    // Navigation properties
    public ICollection<LocationRequest> LocationRequests { get; set; } = new List<LocationRequest>();
    public ICollection<LocationResponse> LocationResponses { get; set; } = new List<LocationResponse>();
}
```

## Step 4: Update Location Models with UserId

**File: `Models/LocationRequest.cs` (UPDATE)**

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
    [Column("user_id")]
    public int UserId { get; set; }  // NEW: Foreign key to Users table

    [Required]
    [MaxLength(20)]
    [Column("phone_number")]
    public string PhoneNumber { get; set; } = string.Empty;

    [Column("timestamp")]
    public DateTime Timestamp { get; set; } = DateTime.UtcNow;

    [Column("is_responded")]
    public bool IsResponded { get; set; } = false;

    // Navigation property
    [ForeignKey("UserId")]
    public User User { get; set; } = null!;  // NEW
}
```

**File: `Models/LocationResponse.cs` (UPDATE)**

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
    [Column("user_id")]
    public int UserId { get; set; }  // NEW: Foreign key to Users table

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

    // Navigation property
    [ForeignKey("UserId")]
    public User User { get; set; } = null!;  // NEW
}
```

## Step 5: Create Authentication DTOs

**File: `Models/DTOs/RegisterDto.cs`**

```csharp
using System.ComponentModel.DataAnnotations;

namespace fiendmyfriends.Models.DTOs;

public class RegisterDto
{
    [Required]
    [MinLength(3)]
    [MaxLength(50)]
    public string Username { get; set; } = string.Empty;

    [Required]
    [EmailAddress]
    [MaxLength(100)]
    public string Email { get; set; } = string.Empty;

    [Required]
    [MinLength(6)]
    [MaxLength(100)]
    public string Password { get; set; } = string.Empty;
}
```

**File: `Models/DTOs/LoginDto.cs`**

```csharp
using System.ComponentModel.DataAnnotations;

namespace fiendmyfriends.Models.DTOs;

public class LoginDto
{
    [Required]
    public string Username { get; set; } = string.Empty;

    [Required]
    public string Password { get; set; } = string.Empty;
}
```

**File: `Models/DTOs/AuthResponseDto.cs`**

```csharp
namespace fiendmyfriends.Models.DTOs;

public class AuthResponseDto
{
    public int UserId { get; set; }
    public string Username { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;
    public string Token { get; set; } = string.Empty;
    public DateTime ExpiresAt { get; set; }
}
```

**File: `Models/DTOs/CreateLocationRequestDto.cs` (UPDATE)**

```csharp
using System.ComponentModel.DataAnnotations;

namespace fiendmyfriends.Models.DTOs;

public class CreateLocationRequestDto
{
    [Required]
    [MaxLength(20)]
    public string PhoneNumber { get; set; } = string.Empty;

    // UserId will come from JWT token, not from request body
}
```

**File: `Models/DTOs/CreateLocationResponseDto.cs` (UPDATE)**

```csharp
using System.ComponentModel.DataAnnotations;

namespace fiendmyfriends.Models.DTOs;

public class CreateLocationResponseDto
{
    [Required]
    [MaxLength(20)]
    public string PhoneNumber { get; set; } = string.Empty;

    [Required]
    public decimal Latitude { get; set; }

    [Required]
    public decimal Longitude { get; set; }

    // UserId will come from JWT token, not from request body
}
```

## Step 6: Create Authentication Service

**File: `Services/IAuthService.cs`**

```csharp
using fiendmyfriends.Models;
using fiendmyfriends.Models.DTOs;

namespace fiendmyfriends.Services;

public interface IAuthService
{
    Task<AuthResponseDto?> RegisterAsync(RegisterDto registerDto);
    Task<AuthResponseDto?> LoginAsync(LoginDto loginDto);
    string GenerateJwtToken(User user);
    bool VerifyPassword(string password, string passwordHash);
    string HashPassword(string password);
}
```

**File: `Services/AuthService.cs`**

```csharp
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using fiendmyfriends.Data;
using fiendmyfriends.Models;
using fiendmyfriends.Models.DTOs;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;

namespace fiendmyfriends.Services;

public class AuthService : IAuthService
{
    private readonly AppDbContext _context;
    private readonly IConfiguration _configuration;

    public AuthService(AppDbContext context, IConfiguration configuration)
    {
        _context = context;
        _configuration = configuration;
    }

    public async Task<AuthResponseDto?> RegisterAsync(RegisterDto registerDto)
    {
        // Check if username already exists
        if (await _context.Users.AnyAsync(u => u.Username == registerDto.Username))
        {
            return null; // Username taken
        }

        // Check if email already exists
        if (await _context.Users.AnyAsync(u => u.Email == registerDto.Email))
        {
            return null; // Email taken
        }

        // Create new user
        var user = new User
        {
            Username = registerDto.Username,
            Email = registerDto.Email,
            PasswordHash = HashPassword(registerDto.Password),
            CreatedAt = DateTime.UtcNow
        };

        _context.Users.Add(user);
        await _context.SaveChangesAsync();

        // Generate token
        var token = GenerateJwtToken(user);
        var expiresAt = DateTime.UtcNow.AddDays(7);

        return new AuthResponseDto
        {
            UserId = user.Id,
            Username = user.Username,
            Email = user.Email,
            Token = token,
            ExpiresAt = expiresAt
        };
    }

    public async Task<AuthResponseDto?> LoginAsync(LoginDto loginDto)
    {
        // Find user by username
        var user = await _context.Users
            .FirstOrDefaultAsync(u => u.Username == loginDto.Username);

        if (user == null)
        {
            return null; // User not found
        }

        // Verify password
        if (!VerifyPassword(loginDto.Password, user.PasswordHash))
        {
            return null; // Invalid password
        }

        // Generate token
        var token = GenerateJwtToken(user);
        var expiresAt = DateTime.UtcNow.AddDays(7);

        return new AuthResponseDto
        {
            UserId = user.Id,
            Username = user.Username,
            Email = user.Email,
            Token = token,
            ExpiresAt = expiresAt
        };
    }

    public string GenerateJwtToken(User user)
    {
        var jwtSettings = _configuration.GetSection("JwtSettings");
        var secretKey = jwtSettings["SecretKey"] ?? throw new InvalidOperationException("JWT SecretKey not configured");
        var issuer = jwtSettings["Issuer"] ?? "FindMyFriendsAPI";
        var audience = jwtSettings["Audience"] ?? "FindMyFriendsApp";

        var securityKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(secretKey));
        var credentials = new SigningCredentials(securityKey, SecurityAlgorithms.HmacSha256);

        var claims = new[]
        {
            new Claim(JwtRegisteredClaimNames.Sub, user.Id.ToString()),
            new Claim(JwtRegisteredClaimNames.UniqueName, user.Username),
            new Claim(JwtRegisteredClaimNames.Email, user.Email),
            new Claim(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString())
        };

        var token = new JwtSecurityToken(
            issuer: issuer,
            audience: audience,
            claims: claims,
            expires: DateTime.UtcNow.AddDays(7),
            signingCredentials: credentials
        );

        return new JwtSecurityTokenHandler().WriteToken(token);
    }

    public bool VerifyPassword(string password, string passwordHash)
    {
        return BCrypt.Net.BCrypt.Verify(password, passwordHash);
    }

    public string HashPassword(string password)
    {
        return BCrypt.Net.BCrypt.HashPassword(password);
    }
}
```

## Step 7: Update AppDbContext

**File: `Data/AppDbContext.cs` (UPDATE)**

```csharp
using Microsoft.EntityFrameworkCore;
using fiendmyfriends.Models;

namespace fiendmyfriends.Data;

public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options)
    {
    }

    public DbSet<User> Users { get; set; }  // NEW
    public DbSet<LocationRequest> LocationRequests { get; set; }
    public DbSet<LocationResponse> LocationResponses { get; set; }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        // Configure User entity
        modelBuilder.Entity<User>(entity =>
        {
            entity.HasIndex(u => u.Username).IsUnique();
            entity.HasIndex(u => u.Email).IsUnique();

            entity.HasMany(u => u.LocationRequests)
                .WithOne(lr => lr.User)
                .HasForeignKey(lr => lr.UserId)
                .OnDelete(DeleteBehavior.Cascade);

            entity.HasMany(u => u.LocationResponses)
                .WithOne(lr => lr.User)
                .HasForeignKey(lr => lr.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        // Configure LocationRequest entity
        modelBuilder.Entity<LocationRequest>(entity =>
        {
            entity.HasIndex(lr => new { lr.UserId, lr.PhoneNumber, lr.Timestamp });
        });

        // Configure LocationResponse entity
        modelBuilder.Entity<LocationResponse>(entity =>
        {
            entity.HasIndex(lr => new { lr.UserId, lr.PhoneNumber, lr.Timestamp });
        });
    }
}
```

## Step 8: Update appsettings.json

**File: `appsettings.json` (UPDATE)**

```json
{
  "Logging": {
    "LogLevel": {
      "Default": "Information",
      "Microsoft.AspNetCore": "Warning"
    }
  },
  "AllowedHosts": "*",
  "ConnectionStrings": {
    "DefaultConnection": "Server=localhost;Port=3306;Database=findmyfriends;User=root;Password=;"
  },
  "JwtSettings": {
    "SecretKey": "YourSuperSecretKeyThatIsAtLeast32CharactersLong!2024",
    "Issuer": "FindMyFriendsAPI",
    "Audience": "FindMyFriendsApp",
    "ExpirationInDays": 7
  }
}
```

**⚠️ IMPORTANT**: Change `SecretKey` to a secure random string before production!

## Step 9: Complete Program.cs with Authentication

**File: `Program.cs` (COMPLETE REPLACEMENT)**

```csharp
using System.Security.Claims;
using System.Text;
using fiendmyfriends.Data;
using fiendmyfriends.Models;
using fiendmyfriends.Models.DTOs;
using fiendmyfriends.Services;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi.Models;

var builder = WebApplication.CreateBuilder(args);

// Add services to the container
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(options =>
{
    options.SwaggerDoc("v1", new OpenApiInfo
    {
        Title = "FindMyFriends API",
        Version = "v1",
        Description = "Location sharing API with JWT authentication"
    });

    // Configure JWT authentication in Swagger
    options.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Name = "Authorization",
        Type = SecuritySchemeType.Http,
        Scheme = "Bearer",
        BearerFormat = "JWT",
        In = ParameterLocation.Header,
        Description = "Enter 'Bearer' followed by your JWT token"
    });

    options.AddSecurityRequirement(new OpenApiSecurityRequirement
    {
        {
            new OpenApiSecurityScheme
            {
                Reference = new OpenApiReference
                {
                    Type = ReferenceType.SecurityScheme,
                    Id = "Bearer"
                }
            },
            Array.Empty<string>()
        }
    });
});

// Configure MySQL with Pomelo
var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");
builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseMySql(connectionString, ServerVersion.AutoDetect(connectionString)));

// Configure JWT Authentication
var jwtSettings = builder.Configuration.GetSection("JwtSettings");
var secretKey = jwtSettings["SecretKey"] ?? throw new InvalidOperationException("JWT SecretKey not configured");

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            ValidIssuer = jwtSettings["Issuer"],
            ValidAudience = jwtSettings["Audience"],
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(secretKey))
        };
    });

builder.Services.AddAuthorization();

// Register services
builder.Services.AddScoped<IAuthService, AuthService>();

// Configure CORS
builder.Services.AddCors(options =>
{
    options.AddDefaultPolicy(policy =>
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

app.UseCors();
app.UseAuthentication();
app.UseAuthorization();

// Helper method to get current user ID from JWT
int GetUserId(ClaimsPrincipal user)
{
    var userIdClaim = user.FindFirst(ClaimTypes.NameIdentifier)?.Value;
    return int.TryParse(userIdClaim, out var userId) ? userId : 0;
}

// ==================== AUTHENTICATION ENDPOINTS ====================

// Register new user
app.MapPost("/api/auth/register", async (RegisterDto dto, IAuthService authService) =>
{
    var result = await authService.RegisterAsync(dto);

    if (result == null)
    {
        return Results.BadRequest(new { message = "Username or email already exists" });
    }

    return Results.Ok(result);
})
.WithTags("Authentication")
.WithOpenApi();

// Login user
app.MapPost("/api/auth/login", async (LoginDto dto, IAuthService authService) =>
{
    var result = await authService.LoginAsync(dto);

    if (result == null)
    {
        return Results.Unauthorized();
    }

    return Results.Ok(result);
})
.WithTags("Authentication")
.WithOpenApi();

// Get current user info
app.MapGet("/api/auth/me", async (ClaimsPrincipal user, AppDbContext db) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var currentUser = await db.Users.FindAsync(userId);
    if (currentUser == null) return Results.NotFound();

    return Results.Ok(new
    {
        userId = currentUser.Id,
        username = currentUser.Username,
        email = currentUser.Email,
        createdAt = currentUser.CreatedAt
    });
})
.RequireAuthorization()
.WithTags("Authentication")
.WithOpenApi();

// ==================== LOCATION REQUESTS ENDPOINTS ====================

// Get all location requests for current user
app.MapGet("/api/requests", async (ClaimsPrincipal user, AppDbContext db, int page = 1, int pageSize = 50) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var requests = await db.LocationRequests
        .Where(r => r.UserId == userId)
        .OrderByDescending(r => r.Timestamp)
        .Skip((page - 1) * pageSize)
        .Take(pageSize)
        .Select(r => new LocationRequestResponseDto
        {
            Id = r.Id,
            PhoneNumber = r.PhoneNumber,
            Timestamp = r.Timestamp,
            IsResponded = r.IsResponded
        })
        .ToListAsync();

    return Results.Ok(requests);
})
.RequireAuthorization()
.WithTags("Location Requests")
.WithOpenApi();

// Get pending location requests for current user
app.MapGet("/api/requests/pending", async (ClaimsPrincipal user, AppDbContext db) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var requests = await db.LocationRequests
        .Where(r => r.UserId == userId && !r.IsResponded)
        .OrderByDescending(r => r.Timestamp)
        .Select(r => new LocationRequestResponseDto
        {
            Id = r.Id,
            PhoneNumber = r.PhoneNumber,
            Timestamp = r.Timestamp,
            IsResponded = r.IsResponded
        })
        .ToListAsync();

    return Results.Ok(requests);
})
.RequireAuthorization()
.WithTags("Location Requests")
.WithOpenApi();

// Create new location request
app.MapPost("/api/requests", async (ClaimsPrincipal user, CreateLocationRequestDto dto, AppDbContext db) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var request = new LocationRequest
    {
        UserId = userId,
        PhoneNumber = dto.PhoneNumber,
        Timestamp = DateTime.UtcNow,
        IsResponded = false
    };

    db.LocationRequests.Add(request);
    await db.SaveChangesAsync();

    var response = new LocationRequestResponseDto
    {
        Id = request.Id,
        PhoneNumber = request.PhoneNumber,
        Timestamp = request.Timestamp,
        IsResponded = request.IsResponded
    };

    return Results.Created($"/api/requests/{request.Id}", response);
})
.RequireAuthorization()
.WithTags("Location Requests")
.WithOpenApi();

// Mark request as responded
app.MapPut("/api/requests/{id}/respond", async (ClaimsPrincipal user, int id, AppDbContext db) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var request = await db.LocationRequests
        .FirstOrDefaultAsync(r => r.Id == id && r.UserId == userId);

    if (request == null)
    {
        return Results.NotFound(new { message = "Request not found or unauthorized" });
    }

    request.IsResponded = true;
    await db.SaveChangesAsync();

    return Results.Ok(new { message = "Request marked as responded" });
})
.RequireAuthorization()
.WithTags("Location Requests")
.WithOpenApi();

// Delete location request
app.MapDelete("/api/requests/{id}", async (ClaimsPrincipal user, int id, AppDbContext db) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var request = await db.LocationRequests
        .FirstOrDefaultAsync(r => r.Id == id && r.UserId == userId);

    if (request == null)
    {
        return Results.NotFound(new { message = "Request not found or unauthorized" });
    }

    db.LocationRequests.Remove(request);
    await db.SaveChangesAsync();

    return Results.Ok(new { message = "Request deleted successfully" });
})
.RequireAuthorization()
.WithTags("Location Requests")
.WithOpenApi();

// ==================== LOCATION RESPONSES ENDPOINTS ====================

// Get all location responses for current user
app.MapGet("/api/responses", async (ClaimsPrincipal user, AppDbContext db) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var responses = await db.LocationResponses
        .Where(r => r.UserId == userId)
        .OrderByDescending(r => r.Timestamp)
        .Select(r => new LocationResponseResponseDto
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
.RequireAuthorization()
.WithTags("Location Responses")
.WithOpenApi();

// Create new location response
app.MapPost("/api/responses", async (ClaimsPrincipal user, CreateLocationResponseDto dto, AppDbContext db) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var response = new LocationResponse
    {
        UserId = userId,
        PhoneNumber = dto.PhoneNumber,
        Latitude = dto.Latitude,
        Longitude = dto.Longitude,
        Timestamp = DateTime.UtcNow
    };

    db.LocationResponses.Add(response);
    await db.SaveChangesAsync();

    var responseDto = new LocationResponseResponseDto
    {
        Id = response.Id,
        PhoneNumber = response.PhoneNumber,
        Latitude = response.Latitude,
        Longitude = response.Longitude,
        Timestamp = response.Timestamp
    };

    return Results.Created($"/api/responses/{response.Id}", responseDto);
})
.RequireAuthorization()
.WithTags("Location Responses")
.WithOpenApi();

// Delete location response
app.MapDelete("/api/responses/{id}", async (ClaimsPrincipal user, int id, AppDbContext db) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var response = await db.LocationResponses
        .FirstOrDefaultAsync(r => r.Id == id && r.UserId == userId);

    if (response == null)
    {
        return Results.NotFound(new { message = "Response not found or unauthorized" });
    }

    db.LocationResponses.Remove(response);
    await db.SaveChangesAsync();

    return Results.Ok(new { message = "Response deleted successfully" });
})
.RequireAuthorization()
.WithTags("Location Responses")
.WithOpenApi();

// ==================== UTILITY ENDPOINTS ====================

// Health check (public endpoint)
app.MapGet("/api/health", () => Results.Ok(new
{
    status = "healthy",
    timestamp = DateTime.UtcNow
}))
.WithTags("Utility")
.WithOpenApi();

// Get statistics for current user
app.MapGet("/api/stats", async (ClaimsPrincipal user, AppDbContext db) =>
{
    var userId = GetUserId(user);
    if (userId == 0) return Results.Unauthorized();

    var totalRequests = await db.LocationRequests.CountAsync(r => r.UserId == userId);
    var pendingRequests = await db.LocationRequests.CountAsync(r => r.UserId == userId && !r.IsResponded);
    var totalResponses = await db.LocationResponses.CountAsync(r => r.UserId == userId);

    return Results.Ok(new
    {
        totalRequests,
        pendingRequests,
        respondedRequests = totalRequests - pendingRequests,
        totalResponses
    });
})
.RequireAuthorization()
.WithTags("Utility")
.WithOpenApi();

app.Run();
```

## Step 10: Run Database Migrations

```powershell
# Navigate to project directory
cd "path\to\fiendmyfriends"

# Remove old migrations (if any exist)
Remove-Item -Recurse -Force Migrations -ErrorAction SilentlyContinue

# Create new migration with User table
dotnet ef migrations add AddAuthentication

# Apply migration to database
dotnet ef database update
```

## Step 11: Test the API

### Start the API

```powershell
dotnet run
```

### Open Swagger UI

Navigate to: http://localhost:5000/swagger

### Test Authentication Flow

**1. Register a new user:**

```bash
curl -X POST "http://localhost:5000/api/auth/register" ^
  -H "Content-Type: application/json" ^
  -d "{\"username\":\"testuser\",\"email\":\"test@example.com\",\"password\":\"password123\"}"
```

**Expected Response:**

```json
{
  "userId": 1,
  "username": "testuser",
  "email": "test@example.com",
  "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "expiresAt": "2025-11-10T12:00:00Z"
}
```

**2. Login:**

```bash
curl -X POST "http://localhost:5000/api/auth/login" ^
  -H "Content-Type: application/json" ^
  -d "{\"username\":\"testuser\",\"password\":\"password123\"}"
```

**3. Test protected endpoint (use token from register/login):**

```bash
curl -X GET "http://localhost:5000/api/requests/pending" ^
  -H "Authorization: Bearer YOUR_TOKEN_HERE"
```

**4. Create location request (authenticated):**

```bash
curl -X POST "http://localhost:5000/api/requests" ^
  -H "Authorization: Bearer YOUR_TOKEN_HERE" ^
  -H "Content-Type: application/json" ^
  -d "{\"phoneNumber\":\"+1234567890\"}"
```

## Database Schema After Migration

```sql
-- Users table
CREATE TABLE users (
    id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME NOT NULL
);

-- Location requests table (with user_id)
CREATE TABLE location_requests (
    id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    phone_number VARCHAR(20) NOT NULL,
    timestamp DATETIME NOT NULL,
    is_responded BOOLEAN DEFAULT FALSE,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_user_phone_time (user_id, phone_number, timestamp)
);

-- Location responses table (with user_id)
CREATE TABLE location_responses (
    id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    phone_number VARCHAR(20) NOT NULL,
    latitude DECIMAL(10,8) NOT NULL,
    longitude DECIMAL(11,8) NOT NULL,
    timestamp DATETIME NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_user_phone_time (user_id, phone_number, timestamp)
);
```

## Security Considerations

### JWT Secret Key

- **Never commit the real secret key to version control**
- Use at least 32 characters, mix of letters, numbers, and symbols
- Use environment variables in production:
  ```bash
  set JWT_SECRET_KEY=YourProductionSecretKey123!
  ```

### Password Security

- BCrypt automatically handles salting
- Passwords are never stored in plain text
- Min length: 6 characters (increase for production)

### CORS Configuration

- Current setup allows all origins (development only)
- For production, specify exact Flutter app origin:
  ```csharp
  policy.WithOrigins("https://yourapp.com")
  ```

### HTTPS

- Use HTTPS in production
- Configure SSL certificates
- Update Flutter app to use https:// URLs

## Troubleshooting

### "JWT SecretKey not configured"

- Verify `appsettings.json` has `JwtSettings.SecretKey`
- Ensure key is at least 32 characters

### "Username already exists"

- Check MySQL database: `SELECT * FROM users WHERE username = 'testuser';`
- Use different username or delete existing user

### Migration fails

- Ensure WAMP Server is running
- Check MySQL credentials in connection string
- Verify database exists: `CREATE DATABASE IF NOT EXISTS findmyfriends;`

### Token validation fails

- Check token hasn't expired (7 days default)
- Verify Issuer and Audience match in appsettings.json
- Ensure "Bearer " prefix in Authorization header

## Next Steps

After backend is working:

1. Update Flutter app to include login/register screens
2. Store JWT token in Flutter secure storage
3. Include token in all API requests
4. Handle token expiration and refresh

Refer to **FLUTTER_AUTHENTICATION_INSTRUCTIONS.md** for Flutter implementation.
