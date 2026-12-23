var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();

app.MapGet("/", () => "Azure App Service starter");
app.MapGet("/health", () => "ok");

app.MapGet("/health/config", (IConfiguration configuration) =>
{
    var value = configuration["Demo:Secret"];
    return !string.IsNullOrWhiteSpace(value) &&
           !value.StartsWith("@Microsoft.KeyVault(", StringComparison.OrdinalIgnoreCase)
        ? Results.NoContent()
        : Results.StatusCode(StatusCodes.Status503ServiceUnavailable);
});

app.Run();
